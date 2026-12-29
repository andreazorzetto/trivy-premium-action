SHELL_FILES := entrypoint.sh test-manual.sh scripts/release-notes.sh test/bin/docker

.PHONY: all
all: lint test

.PHONY: lint
lint: shellcheck
	actionlint

.PHONY: shellcheck
shellcheck:
	shellcheck $(SHELL_FILES)

.PHONY: test
test:
	bats test/
