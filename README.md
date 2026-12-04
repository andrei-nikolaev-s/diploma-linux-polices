# Alt linux policies scripts (diploma project)
## Navigation:
1. [What is this repository about](#what-is-this-repository-about)
2. [What it contains](#what-it-contains)
3. [What it doesn't contain](#what-it-doesnt-contain)
4. [Important information](#important-information)

## What is this repository about
This repository was used as a tool for research (theoretical part) and development of scripts (practical part) for my diploma "Development of a methodology for incorporation of domestic operational system into the informational-technological infrastructure of NCCE".
It features helpers for the process of writing (GOST automatization), actual scripts used for configuration and policies and images, displaying the process in detail.

## What it contains
This repository contains 3 types of files:
1. parser.py and templates for it (templates/ folder). The parser.py script was used for automating documentation creation without need for constant re-formatting of Word documents. template.xml is example file of how the XML file would look like, while the template.docx is a blank template with pre-set borders for copying into generated doc.
2. Scripts (scripts/ folder). Those are files that run the practical part of diploma - configurations and policies. There are 10 files in total, 7 of which correspond to the after installing first-time configuration, and the other 3 are policies related.
3. Screenshots (info/images/folder). There 10 categories of screenshots, all of which demonstrate some part of the project - automatic, or an equivalent manual setup.

## What it doesn't contain
Although this repository is about the diploma, it does not contain the diploma itself. The purpose of this repository was to provide version control for automation and practical part, not the diploma itself, so all .docx files were ignored (as well as raw .xml layout), except the template.

## Important information
This repository is not the original one I used. It was cleared from some forgotten parts using filter-repo and manually cleared through git rebase for tidier and more coherent content and history. The core files (scripts, screenshots, templates) stayed exactly as they were presented originally, except maybe for squashing multiple commits into one.