# Solargraph-Rails development guide

## Debugging workflow / test matrix issues locally

```sh
npm install -g act
act pull_request
```

## Completion coverage tracking

Solargraph-Rails uses a [set of yaml files](https://github.com/iftheshoefritz/solargraph-rails/tree/master/spec/definitions) to track coverage of found completions.
Those yaml files are generated at runtime from a dummy Rails apps in the spec/rails* directories.

The main goal is to catch any regressions in case of any change. In case a method completion is marked completed and it is not found in solargraph completions, the tests will fail.

### Checking coverage

To see what is completion coverage for solargraph-rails, run the tests with the `PRINT_STATS=true` environment variable:

```
$ PRINT_STATS=true bundle exec rspec
```

What you will see in test output is reported coverage for classes that are tracked:

```
{:class_name=>"ActiveRecord::Base", :total=>800, :covered=>321, :typed=>10, :percent_covered=>40.1, :percent_typed=>1.3}
  provides completions for ActiveRecord::Base
```

### Updating assertions

In case an improvement is made, and more completions are found then being asserted, tests will throw a warning:

```
ActionDispatch::Routing::Mapper.try! is marked as skipped in spec/definitions/routes.yml, but is actually present.
Consider setting skip=false
  provides completions for ActionDispatch::Routing::Mapper
```

In this case there are 2 options:
1. Manually updating yml file and setting `skip: false` for that method
2. Updating yml file in place by passing `update: true` to assertion:

```diff
     assert_matches_definition(
       map,
       'ActionDispatch::Routing::Mapper',
       'rails5/routes',
+      update: true
     )
   end
```

Setting `FORCE_UPDATE=true` in the environment does the same for every assertion without editing specs.

In case of option 2, don't forget to remove the flag after yml file has been updated. Also review git diff, to make sure that no regressions have been set (skip=true was set for entries which previously had skip=false)

A quick way if you want to just start with the existing items:

```
script/copy_definitions.rb 0.57.0 0.58.0
```

### Adding or dropping a Solargraph version in CI

Skip lists are keyed by `MATRIX_SOLARGRAPH_VERSION` (when `CI` is set), so each matrix version needs its own entries.

A bare version skips every Rails version.

An item with `rails:` skips only the Rails versions (major.minor) it lists.
It is a legacy shim for Solargraph releases below 0.60, which cannot let an annotation win over older RBS; delete the `rails:` form when 0.57 and 0.58 leave the CI matrix.
On any other version (0.60 and later, or `branch-*`) the specs raise on a `rails:` item: fix a Rails-version type gap there with an annotation (e.g. a file in a Rails-version-scoped directory such as `annotations/rails_before_7_2/`), not a scoped skip.

```yaml
ActionController::Base#authenticate_with_http_token:
  types:
  - generic<T>
  - nil
  skip:
  - 0.48.0
  - solargraph: 0.57.0
    rails: ['7.0', '7.1']
```

`FORCE_UPDATE` writes these only below 0.60: a failure adds the current Rails version to that version's `rails:` list, and a pass on a skipped version keeps the skip for the other Rails versions that `.github/workflows/test.yml` runs it with.
A `rails:` list that covers them all collapses back to a bare version.
On 0.60 and later a failure adds a bare version and a pass removes it outright.

An `unstable:` list, in the same forms as `skip:`, names Solargraph versions on which an entry's result changes from run to run (for example with an empty or a filled cache).
On those versions the specs check nothing for the entry and count it as skipped, and `FORCE_UPDATE` leaves its `skip:` and `types:` as they are.
Scripts rewrite these files without their comments, so cite the Solargraph issue in the commit message instead.

```yaml
ActiveRecord::Base.new:
  types:
  - self
  unstable:
  - 0.63.0
```

To add a version, add it to the `solargraph-version` matrix in `.github/workflows/test.yml` (plus Ruby `exclude` entries if its `required_ruby_version` rules some out), then record its skips with the update run:

```
export CI=true MATRIX_SOLARGRAPH_VERSION=0.61.0 MATRIX_RAILS_VERSION=8.0
bundle update solargraph rails rbs
(cd spec/rails8 && bundle install && bundle exec --gemfile ../../Gemfile rbs collection update)
FORCE_UPDATE=true bundle exec rspec
```

Review the diff as described above, and repeat for any Rails version whose run still fails in CI.

To drop a version, remove it from the matrix and from the skip lists:

```
script/remove_definitions.rb 0.58.1
```

### Generating assertions

In case a new set of assertion files has to be created (for a new Rails version for example), a script can be used - https://github.com/iftheshoefritz/solargraph-rails/blob/master/script/generate_definitions.rb.

All you have to do is execute the script and pass it a path to rails app:

```
cd spec/rails8
rails g model model
rails db:drop db:create db:migrate
bundle exec ruby ../../script/generate_definitions.rb .
```

Move .yml files into place, then make sure to review the script and uncomment relevant parts

## Preparing a release (maintainers)

1. Look up [most recent release](https://rubygems.org/gems/solargraph-rails)
2. Open up [commit list](https://github.com/iftheshoefritz/solargraph-rails/compare/v1.2.4...main)
3. Update [CHANGELOG.md](./CHANGELOG.md)
4. Flip to 'files changed view' and refine updates
5. Bump [version](./lib/solargraph/rails/version.rb) appropriately
6. Create branch, commit and merge changes - "Prepare for vX.Y.Z release", branch: `prepare_vX.Y.Z_release`
7. `git config branch.main.remote`
8. Ensure your local main branch is directly from iftheshoefritz
9. `direnv block`
10. `git checkout main && git pull && bundle install && bundle exec rake release`
11. `direnv allow`
