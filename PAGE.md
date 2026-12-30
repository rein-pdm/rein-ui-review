# What is a page

A page a person sees is a response or template that produces HTML or text for a
browser or an email client. The type of the repository does not matter. A CLI or
a backend can serve a page.

The patterns that find candidates are in `frameworks.txt`. A framework that is not
in that list is found only by the review question about pages, so check it by hand.

## Exemptions

A candidate is exempt only for one of these reasons. Each exemption needs evidence
as `path:line`: the line that shows the reason.

- `json-only`: the response sets `application/json`. The evidence can be in a
  helper or outside the diff.
- `health-check`: the route that a machine probe calls.
- `file-download`: the response sets `Content-Disposition: attachment`.
- `test-fixture`: the test that loads the file.
- `text-email`: the send call of an email with no HTML part. A `text/plain` page for
  a browser is never exempt by this reason.
- `not-a-page`: the matched line produces no page, such as a comment, a machine
  metrics route, or a call that opens an outside site. The evidence is the line that
  shows it.

Any other reason is not valid. Answer `undesigned` or `designed` instead.

## Unstyled

A page is unstyled when it has no stylesheet link, no `<style>`, no inline `style`
attribute and no CSS import. This applies to the page and to its layouts. A stylesheet
from a CDN or from another repository counts as a stylesheet.

## Default browser HTML

Default browser HTML uses only bare structural tags. It has no `class`, `id` or
`style` attribute.
