"""Generate Harbor's instruction text from the public task-page brief."""
from html.parser import HTMLParser
from pathlib import Path
import re


class BriefParser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.active = False
        self.found = False
        self.closed = False
        self.parts = []

    def handle_starttag(self, tag, attrs):
        if tag == "article" and dict(attrs).get("id") == "agent-brief":
            if self.found:
                raise ValueError("duplicate agent-brief")
            self.active = self.found = True
        if not self.active:
            return
        if tag == "code":
            self.parts.append("`")
        elif tag in {"p", "h2", "h3", "pre", "li", "br"}:
            self.parts.append("\n")

    def handle_endtag(self, tag):
        if not self.active:
            return
        if tag == "article":
            self.active = False
            self.closed = True
        elif tag == "code":
            self.parts.append("`")
        elif tag in {"p", "h2", "h3", "pre", "li"}:
            self.parts.append("\n")

    def handle_data(self, data):
        if self.active:
            self.parts.append(data)


def read_brief(page: Path) -> str:
    parser = BriefParser()
    parser.feed(page.read_text())
    parser.close()
    body = re.sub(r"\n[\t ]*\n(?:[\t \n]*\n)?", "\n\n", "".join(parser.parts)).strip()
    if not parser.closed or not body:
        raise ValueError(f"{page}: missing or incomplete agent-brief")
    return body + "\n"
