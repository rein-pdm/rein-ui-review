# rein-ui-review

A [Rein](https://rein-lang.com) program. It reviews how the screens of one pull request look and returns findings. It never changes code and never posts. How a person uses the screens is [ux-review](https://github.com/tupe12334/rein-ux-review). Pictures are [asset-review](https://github.com/tupe12334/rein-asset-review).

```sh
rein install -g github:tupe12334/rein-ui-review#v0.3.0
```

```rein
import { main as uiReview } from "ui-review";

const ui: Ui = await uiReview(pr=pr);
```

`review-handler` calls it. Run `rein check .` before a change.

## Pages

A page is a response or template that produces HTML or text for a browser or an
email client. [PAGE.md](PAGE.md) defines it, the exemptions and the design rules.
[frameworks.txt](frameworks.txt) lists the patterns that find candidate pages.

The review finds the candidate pages of a PR and answers each one. The scripts in `scripts/` do the work:

- `scripts/page-candidates.sh <pr>` prints each added line that may serve a page, as
  `<path>:<line>: <kind>`. It prints `none` when nothing matches.
- `scripts/design-reference.sh <pr>` prints the link of the design reference, or `none`.
- `scripts/page-findings.sh <candidates> <answers>` turns the answers into finding lines,
  or `-`. The answers are tab-separated, one line for each candidate.
- `scripts/not-run.sh` prints the one failure line. A script prints it when it fails.

An exempt page with the reason `not-a-page` or `text-email` gives a Minor line, so a person
can confirm it. Every other exemption passes without a line.

## Check

This repository has no CI. Run these commands before a change:

```sh
npm test        # runs every scripts/test-*.sh, with no network
rein check .   # checks the Rein program
npm pack --dry-run   # lists the files the package ships
```

## Limits

- A framework that is not in `frameworks.txt` is found only by the review question
  about pages. Add its pattern as a normal change.
- A private `design-system` repository without access looks like "not found".
- Evidence is checked for its form only. A `path:line` is accepted when it has that shape.
