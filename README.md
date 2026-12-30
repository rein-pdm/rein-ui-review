# rein-ui-review

A [Rein](https://rein-lang.com) program. It reviews how the screens of one pull request look and returns findings. It never changes code and never posts. How a person uses the screens is [ux-review](https://github.com/tupe12334/rein-ux-review). Pictures are [asset-review](https://github.com/tupe12334/rein-asset-review).

```sh
rein install -g github:tupe12334/rein-ui-review#v0.1.2
```

```rein
import { main as uiReview } from "ui-review";

const ui: Ui = await uiReview(pr=pr);
```

`review-handler` calls it. Run `rein check .` before a change.

## License

[PolyForm Shield 1.0.0](LICENSE).
