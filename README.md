# DashboardClient

Welcome to your new gem! In this directory, you'll find the files you need to be able to package up your Ruby library into a gem. Put your Ruby code in the file `lib/dashboard_client`. To experiment with that code, run `bin/console` for an interactive prompt.

TODO: Delete this and the text above, and describe your gem

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'dashboard_client'
```

And then execute:

    $ bundle install

Or install it yourself as:

    $ gem install dashboard_client

## Application event source

`DashboardClient::ApplicationEvent.fetch` retrieves an application event and its
sections using the signed staff-scoped Dashboard endpoint:

```ruby
event = DashboardClient::ApplicationEvent.fetch(
  reference: {'id' => '634'}, # Alternatively: {'slug' => 'test-tour'}
  actor_uid: staff.uid,
  secret: ENV.fetch('DROOM_AUTH_SECRET')
)
event.fetch('sessions')
```

Set `DASHBOARD_API_URL` to the Dashboard backend reachable by the caller. Supply
the same authentication secret used by Dashboard. Tokens expire after 60 seconds;
Dashboard rechecks the staff account and event permissions. Requests use a
10-second timeout and a 3-second connection timeout. Configuration, HTTP,
network and invalid-response errors raise
`DashboardClient::ApplicationEvent::Unavailable`; callers must surface them.

The result is a string-keyed hash containing `id`, `participation_method` and
`sessions`. The caller remains responsible for validating public event URLs
against its configured CSW origin and checking session completeness before
publishing a form.

This client uses Faraday 2's built-in JSON response middleware; the obsolete
Faraday 1 `faraday_middleware` dependency is no longer required.

For Applications development, its Git dependency can use this local checkout:

```sh
bundle config set --local local.dashboard_client ../Gems/dashboard_client
bundle install
```

Before deploying, publish the 0.12.2 changes to this repository's `main` branch,
remove the override in Applications, and refresh its lockfile:

```sh
bundle config unset --local local.dashboard_client
bundle update dashboard_client
```

Commit that refreshed Applications lockfile. A lockfile resolved against
uncommitted local gem changes does not make those changes available to CI.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and tags, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/[USERNAME]/dashboard_client.


## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
