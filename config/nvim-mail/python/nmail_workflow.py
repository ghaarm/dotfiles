#!/usr/bin/env python3
"""MIME and HTML processing for the isolated nvim-mail profile."""

import base64
import html
import json
import mimetypes
import os
import secrets
import subprocess
import sys
from email import policy
from email.message import EmailMessage
from email.parser import BytesParser
from email.utils import format_datetime, getaddresses, make_msgid
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import unquote, urlsplit

import bleach


TAGS = {
    "a", "b", "blockquote", "br", "code", "dd", "del", "div", "dl", "dt",
    "em", "h1", "h2", "h3", "h4", "h5", "h6", "hr", "i", "img", "li",
    "ol", "p", "pre", "s", "span", "strong", "sub", "sup", "table", "tbody",
    "td", "th", "thead", "tr", "u", "ul",
}
IMAGE_TYPES = {"image/png", "image/jpeg", "image/gif", "image/webp"}
HEADERS = {"From", "To", "Cc", "Bcc", "Subject", "In-Reply-To", "References"}
CSP = "default-src 'none'; img-src data:; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; object-src 'none'; frame-src 'none'; connect-src 'none'"
STYLE = "body{font:16px/1.5 system-ui,sans-serif;max-width:72ch;margin:2rem auto;padding:0 1rem;color:#222;background:#fff}pre,code{font-family:ui-monospace,monospace}pre{overflow:auto;background:#f5f5f5;padding:1rem}blockquote{border-left:3px solid #bbb;margin-left:0;padding-left:1rem;color:#555}table{border-collapse:collapse}td,th{border:1px solid #ccc;padding:.3rem .6rem}img{max-width:100%}"


def _cid_images(message):
    images = {}
    for part in message.walk():
        content_id = part.get("Content-ID", "").strip("<>").lower()
        if not content_id or part.get_content_type() not in IMAGE_TYPES:
            continue
        data = part.get_payload(decode=True)
        if data and len(data) <= 10 * 1024 * 1024:
            images[content_id] = "data:" + part.get_content_type() + ";base64," + base64.b64encode(data).decode("ascii")
    return images


def _sanitize(fragment, images=None, missing_image_label=False):
    images = images or {}

    def allowed(tag, name, value):
        if tag == "a" and name == "href":
            parsed = urlsplit(value.strip())
            return parsed.scheme.lower() in {"http", "https", "mailto"}
        if tag == "img" and name == "src":
            return value.lower().startswith("cid:") and unquote(value[4:]).strip("<>").lower() in images
        if tag == "img" and name == "alt":
            return True
        return False

    cleaned = bleach.clean(fragment, tags=TAGS, attributes=allowed,
                           protocols={"http", "https", "mailto", "cid"}, strip=True)
    if not images and not missing_image_label:
        return cleaned

    from html.parser import HTMLParser

    class ReplaceCid(HTMLParser):
        def __init__(self):
            super().__init__(convert_charrefs=False)
            self.output = []

        def handle_starttag(self, tag, attrs):
            if tag == "img" and missing_image_label and not any(key == "src" and value for key, value in attrs):
                alt = next((value or "" for key, value in attrs if key == "alt"), "")
                label = "Bild nicht verfügbar" + (": " + alt if alt else "")
                self.output.append("<span>[" + html.escape(label) + "]</span>")
                return
            values = []
            for key, value in attrs:
                if tag == "img" and key == "src" and value and value.lower().startswith("cid:"):
                    value = images.get(unquote(value[4:]).strip("<>").lower(), "")
                values.append(" " + key + '="' + html.escape(value or "", quote=True) + '"')
            self.output.append("<" + tag + "".join(values) + ">")

        def handle_endtag(self, tag):
            self.output.append("</" + tag + ">")

        def handle_data(self, data):
            self.output.append(data)

        def handle_entityref(self, name):
            self.output.append("&" + name + ";")

        def handle_charref(self, name):
            self.output.append("&#" + name + ";")

    parser = ReplaceCid()
    parser.feed(cleaned)
    return "".join(parser.output)


def _document(fragment, live=False):
    nonce = secrets.token_urlsafe(24) if live else ""
    csp = CSP + ("; script-src 'nonce-" + nonce + "'" if live else "")
    refresh = ('<script nonce="' + nonce + '">setInterval(function(){location.reload()},1000)</script>') if live else ""
    return ('<!doctype html><html lang="de"><head><meta charset="utf-8">'
            '<meta http-equiv="Content-Security-Policy" content="' + csp + '">'
            '<title>Mail-Vorschau</title><style>' + STYLE + '</style></head><body>'
            + fragment + refresh + '</body></html>')


def _render_received_message(message, missing_image_label=False):
    html_part = message.get_body(preferencelist=("html",))
    if html_part and html_part.get_content_type() == "text/html":
        fragment = _sanitize(html_part.get_content(), _cid_images(message), missing_image_label)
    else:
        plain = message.get_body(preferencelist=("plain",))
        fragment = "<pre>" + html.escape(plain.get_content() if plain else "") + "</pre>"
    return _document(fragment).encode("utf-8")


def render_received(raw):
    return _render_received_message(BytesParser(policy=policy.default).parsebytes(raw))


def render_viewer(raw, kind):
    if kind not in {"received", "draft"}:
        raise ValueError("Invalid viewer kind")
    message = BytesParser(policy=policy.default).parsebytes(raw)
    plain_part = message.get_body(preferencelist=("plain",))
    html_part = message.get_body(preferencelist=("html",))
    if plain_part:
        plain = plain_part.get_content()
    else:
        plain = html.unescape(bleach.clean(_sanitize(html_part.get_content()), tags=[], strip=True)) if html_part else ""
    subject = " ".join(str(message.get("Subject", "")).split())[:200]
    if not plain_part and not html_part:
        plain = "Kein lesbarer Nachrichtentext vorhanden."
        rendered = _document("<pre>" + html.escape(plain) + "</pre>")
    else:
        rendered = _render_received_message(message, missing_image_label=True).decode("utf-8")
    return json.dumps({"version": 1, "kind": kind, "subject": subject,
                       "html": rendered,
                       "plain": plain}, ensure_ascii=False).encode("utf-8")


def render_markdown(source):
    result = subprocess.run(
        ["pandoc", "--from=markdown+pipe_tables-raw_html-raw_tex", "--to=html5", "--wrap=none"],
        input=source.encode("utf-8"), stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        check=True,
    )
    return _sanitize(result.stdout.decode("utf-8"))


def forward_info(raw, asset_dir, headers_only=False):
    message = BytesParser(policy=policy.default).parsebytes(raw)
    subject = str(message.get("Subject", ""))
    if headers_only:
        return {"subject": subject, "attachments": []}
    plain = message.get_body(preferencelist=("plain",))
    if plain:
        body = plain.get_content()
    else:
        html_part = message.get_body(preferencelist=("html",))
        if html_part:
            safe = _sanitize(html_part.get_content())
            result = subprocess.run(
                ["w3m", "-T", "text/html", "-dump", "-o", "display_image=0", "-o", "use_cookie=0"],
                input=safe.encode("utf-8"), stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                check=True,
            )
            body = result.stdout.decode("utf-8")
        else:
            body = ""
    paths = []
    for number, part in enumerate(message.walk(), 1):
        if part.is_multipart() or not (part.get_filename() or part.get_content_disposition() == "attachment" or part.get("Content-ID")):
            continue
        payload = part.get_payload(decode=True)
        if payload is None:
            continue
        original = part.get_filename() or "attachment"
        safe_name = Path(original.replace("\\", "/")).name
        safe_name = "".join(c for c in safe_name if c.isprintable() and c not in "/\\:")[:120]
        if safe_name in {"", ".", ".."}:
            safe_name = "attachment"
        path = Path(asset_dir) / (str(number) + "-" + safe_name)
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, "wb") as output:
            output.write(payload)
        paths.append(str(path))
    return {
        "from": str(message.get("From", "")),
        "to": str(message.get("To", "")),
        "date": str(message.get("Date", "")),
        "subject": subject,
        "body": body,
        "attachments": paths,
    }


def _valid_address_header(value):
    addresses = getaddresses([value])
    return bool(addresses) and all(
        address and "@" in address and not any(c.isspace() for c in address)
        for _, address in addresses
    )


def build_send(data):
    headers = data["headers"]
    if set(headers) - HEADERS or not headers.get("From") or not any(headers.get(k) for k in ("To", "Cc", "Bcc")):
        raise ValueError("Missing or unsupported mail headers")
    for name, value in headers.items():
        if not isinstance(value, str) or "\r" in value or "\n" in value:
            raise ValueError("Invalid mail header")
        if name in {"From", "To", "Cc", "Bcc"} and value and not _valid_address_header(value):
            raise ValueError("Invalid mailbox header")
    if len(getaddresses([headers["From"]])) != 1:
        raise ValueError("Exactly one sender is required")

    message = EmailMessage(policy=policy.SMTP)
    for name in ("From", "To", "Cc", "Bcc", "Subject", "In-Reply-To", "References"):
        if headers.get(name):
            message[name] = headers[name]
    message["Date"] = format_datetime(datetime.now(timezone.utc))
    message["Message-ID"] = make_msgid()
    body = data.get("body", "")
    if not isinstance(body, str):
        raise ValueError("Invalid message body")
    message.set_content(body, charset="utf-8")
    if data.get("format") == "markdown":
        message.add_alternative(render_markdown(body), subtype="html", charset="utf-8")
    elif data.get("format") != "plain":
        raise ValueError("Invalid message format")

    for item in data.get("attachments", []):
        path = Path(item)
        if not path.is_file():
            raise ValueError("Attachment missing: " + path.name)
        if path.suffix.lower() == ".eml":
            raw = path.read_bytes()
            original = BytesParser(policy=policy.SMTP).parsebytes(raw)
            if original.as_bytes(policy=policy.SMTP) != raw:
                raise ValueError("Original message cannot be attached without changing its bytes")
            message.add_attachment(original, subtype="rfc822", filename=path.name, cte="8bit")
            continue
        content_type = mimetypes.guess_type(path.name)[0]
        content_type = content_type or "application/octet-stream"
        main, sub = content_type.split("/", 1)
        message.add_attachment(path.read_bytes(), maintype=main, subtype=sub, filename=path.name)
    return message.as_bytes()


def main():
    mode = sys.argv[1]
    raw = sys.stdin.buffer.read()
    if mode == "render-received":
        output = render_received(raw)
    elif mode == "render-viewer":
        output = render_viewer(raw, sys.argv[2])
    elif mode == "render-markdown":
        output = _document(render_markdown(raw.decode("utf-8"))).encode("utf-8")
    elif mode == "render-live":
        output = _document(render_markdown(raw.decode("utf-8")), live=True).encode("utf-8")
    elif mode == "build-send":
        output = build_send(json.loads(raw))
    elif mode == "forward-info":
        output = json.dumps(forward_info(raw, sys.argv[2], "--headers-only" in sys.argv[3:]), ensure_ascii=False).encode("utf-8")
    else:
        raise ValueError("Unknown mode")
    sys.stdout.buffer.write(output)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, LookupError, subprocess.CalledProcessError, UnicodeError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
