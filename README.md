# spirely

The Rails engine behind [Spirely](https://5stones.io/spirely), church
software for kids ministry, families and staff that works alongside
Planning Center. The hosted app (`spirely.cloud`, many churches) and a
self-hosted app both mount it.

It has churches and staff, families and kids, sign-in (Rodauth under
`/auth`: email + password, with an authenticator code for staff), Planning
Center sync (people, households, Check-Ins, Groups, Services, Calendar), and the JSON
API under `/api/v1`. Ministry features such as Kids Ministry, Small Groups,
Kudos and Ministry Planning are modules a church turns on.

The repo is also a standalone Rails app, so the gem runs its own specs:

```sh
bundle install
bin/rails db:create db:migrate
RAILS_ENV=test bin/rails db:create db:schema:load
bundle exec rspec
```

## Contributing

Bug reports, ideas and pull requests are welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md), and please report security problems
privately as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
