# Contributing to spirely

Thanks for helping! This repo is the Rails engine behind [Spirely](https://5stones.io/spirely), church software for kids ministry, families and staff that works alongside Planning Center. It's a gem that the hosted
app and a self-hosted app both mount, and it's also a standalone Rails app
so it can run its own specs.

By taking part you agree to follow our [Code of Conduct](CODE_OF_CONDUCT.md).

## Questions, bugs and ideas

- **Bugs and feature ideas:** open an [issue](https://github.com/5stones-io/spirely/issues/new/choose)
  using one of the forms.
- **Security problems:** please don't open a public issue. See
  [SECURITY.md](SECURITY.md).
- **Never paste real church data** (names, phone numbers, emails, kids'
  details) into an issue or PR. Use made-up examples.

## Setting up

You need Ruby 3.3 (see `.ruby-version`) and PostgreSQL.

```sh
bundle install
bin/rails db:create db:migrate
RAILS_ENV=test bin/rails db:create db:schema:load
bundle exec rspec
```

## Making a change

1. Fork the repo and create a branch from `main`.
2. **Write the test first.** For a bug, add a spec that reproduces it and
   fails, then fix it. For a feature, add specs for what it should do, see
   them fail, then write the code. Commit them together.
3. Run `bundle exec rspec`. CI runs the same suite on every pull request,
   and a PR needs it green before it's merged.
4. Open a pull request into `main` and fill in the template. Link the
   issue it fixes with `Closes #123` so the issue closes when the PR
   merges.

Keep a pull request to one change. If you're planning something large,
open an issue first so we can agree on the approach before you build it.

## Finding something to work on

Issues labelled [`good first issue`](https://github.com/5stones-io/spirely/labels/good%20first%20issue)
are small and well described. [`help wanted`](https://github.com/5stones-io/spirely/labels/help%20wanted)
marks issues we'd welcome a PR for.

## License

By contributing, you agree that your contributions are licensed under the
[MIT License](LICENSE).
