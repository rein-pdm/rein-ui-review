# rein-ui-review

A [Rein](https://rein-lang.com) program. It reviews how the screens of one pull request look and returns findings. It never changes code and never posts. How a person uses the screens is [ux-review](https://github.com/tupe12334/rein-ux-review). Pictures are [asset-review](https://github.com/tupe12334/rein-asset-review).

```sh
rein install -g github:tupe12334/rein-ui-review#v0.2.0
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

This release adds the page scripts in `scripts/`. The review program does not call them yet:

- `scripts/page-candidates.sh <pr>` finds the candidate pages of a pull request.
- `scripts/design-reference.sh <pr>` finds the design reference of a pull request.
- `scripts/not-run.sh` prints the failure line that a script prints when it fails.


## Check

This repository has no CI. Before a change, run `npm test` (needs `sh`, `npm` and `jq`) and `rein check .`.

## Limits

- Evidence is checked for its form only. A `path:line` is accepted when it has that shape.

## License

[PolyForm Shield 1.0.0](LICENSE).
