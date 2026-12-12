import json
import sys
from html.parser import HTMLParser


class BaseCvPage(HTMLParser):
    def __init__(self):
        super().__init__()
        self.section = None
        self.in_ld_json = False
        self.ld_json = ""
        self.h3 = None
        self.h3_done = False
        self.link_depth = 0
        self.main_depth = 0
        self.in_sidebar = False
        self.in_contact = False
        self.text = []
        self.names = {"experience": [], "projects": []}

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        classes = (attrs.get("class") or "").split()
        if tag == "main":
            self.main_depth += 1
        elif tag == "header" and "cv-sidebar" in classes:
            self.in_sidebar = True
        elif tag == "ul" and "cv-contact" in classes:
            self.in_contact = True
        elif tag == "section":
            self.section = attrs.get("aria-labelledby")
        elif tag == "script" and attrs.get("type") == "application/ld+json":
            self.in_ld_json = True
        elif tag == "h3" and self.section in self.names:
            self.h3, self.h3_done = "", False
        elif self.h3 is not None and tag == "a":
            self.link_depth += 1
        elif self.h3 is not None and tag == "span" and "cv-muted" in classes:
            self.h3_done = True

    def handle_endtag(self, tag):
        if tag == "main":
            self.main_depth -= 1
        elif tag == "header":
            self.in_sidebar = False
        elif tag == "ul":
            self.in_contact = False
        elif tag == "section":
            self.section = None
        elif tag == "script":
            self.in_ld_json = False
        elif tag == "a" and self.link_depth:
            self.link_depth -= 1
        elif tag == "h3" and self.h3 is not None:
            self.names[self.section].append(" ".join(self.h3.split()))
            self.h3 = None

    def handle_data(self, data):
        if (self.main_depth or (self.in_sidebar and not self.in_contact)) and data.strip():
            self.text.append(" ".join(data.split()))
        if self.in_ld_json:
            self.ld_json += data
        elif self.h3 is not None and not self.h3_done and not self.link_depth:
            self.h3 += data


parser = BaseCvPage()
parser.feed(sys.stdin.read())
skills = json.loads(parser.ld_json)["mainEntity"].get("knowsAbout", []) if parser.ld_json else []
groups = {"Skill": skills, "Experience": parser.names["experience"], "Project": parser.names["projects"]}
print(json.dumps(groups, ensure_ascii=False, indent=2))
print()
print("\n".join(parser.text))
if not skills or not parser.names["experience"]:
    sys.exit("No Skills or no Experiences found: this isn't the CV page.")
