fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## Android

### android build

```sh
[bundle exec] fastlane android build
```

Build release AAB

### android deploy_closed

```sh
[bundle exec] fastlane android deploy_closed
```

Upload latest AAB to Play Store (closed testing / alpha)

### android deploy_internal_draft

```sh
[bundle exec] fastlane android deploy_internal_draft
```

Upload latest AAB to Play Store (internal - works for draft apps)

### android deploy_internal

```sh
[bundle exec] fastlane android deploy_internal
```

Upload AAB to Play Store (internal track)

### android deploy

```sh
[bundle exec] fastlane android deploy
```

Upload AAB to Play Store (production)

### android release_internal

```sh
[bundle exec] fastlane android release_internal
```

Build and deploy to internal track

### android release

```sh
[bundle exec] fastlane android release
```

Build and deploy to production

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
