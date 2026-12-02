.PHONY: build test format format-check deploy

build:
	gleam build

test:
	npm test

format:
	gleam format src test

format-check:
	gleam format --check src test

deploy:
	npx wrangler deploy
