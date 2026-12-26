# Report template Makefile
#
# Usage:
#   make                  — build the examples and recipes (examples/*.pdf, recipes/*.pdf)
#   make recipes          — build just the recipes
#   make install          — install the templates, filters and defaults for system-wide use
#   make docker           — build the Docker image
#   make clean            — remove generated files

PANDOC      = pandoc
PANDOC_DATA = $(HOME)/.local/share/pandoc
EXAMPLES    = $(patsubst examples/%.md,examples/%.pdf,$(wildcard examples/*.md))
RECIPES     = $(patsubst recipes/%.md,recipes/%.pdf,$(wildcard recipes/*.md))
FILTERS     = $(wildcard filters/*.lua)

# Local builds read the templates and filters straight from this checkout.
PANDOC_FLAGS = --data-dir=. --defaults=report-defaults.yaml --resource-path=examples
RECIPE_FLAGS = --data-dir=. --defaults=recipe-defaults.yaml --resource-path=recipes

all: $(EXAMPLES) $(RECIPES)

recipes: $(RECIPES)

examples/%.pdf: examples/%.md report.typst theme.typst report-defaults.yaml $(FILTERS)
	$(PANDOC) $(PANDOC_FLAGS) $< -o $@

recipes/%.pdf: recipes/%.md recipe.typst theme.typst recipe-defaults.yaml filters/recipe.lua
	$(PANDOC) $(RECIPE_FLAGS) $< -o $@

# Symlink the templates and filters into pandoc's data dir so edits here take effect immediately
# (re-run after editing a *-defaults.yaml, which is copied rather than linked).
# Afterwards: pandoc input.md -d report -o output.pdf (or -d recipe)
install:
	mkdir -p $(PANDOC_DATA)/templates $(PANDOC_DATA)/filters $(PANDOC_DATA)/defaults
	for t in report recipe theme; do ln -sf $(CURDIR)/$$t.typst $(PANDOC_DATA)/templates/$$t.typst; done
	# a generated copy, not a symlink: the font path must be absolute outside this checkout
	sed 's#--font-path=fonts#--font-path=$(CURDIR)/fonts#' report-defaults.yaml > $(PANDOC_DATA)/defaults/report.yaml
	sed 's#--font-path=fonts#--font-path=$(CURDIR)/fonts#' recipe-defaults.yaml > $(PANDOC_DATA)/defaults/recipe.yaml
	for f in $(FILTERS) filters/report.lua; do ln -sf $(CURDIR)/$$f $(PANDOC_DATA)/filters/$$(basename $$f); done
	@echo "Installed. Use: pandoc input.md -d report -o output.pdf (or -d recipe)"

IMAGE = typst-report
docker:
	docker build -t $(IMAGE) .

clean:
	rm -f examples/*.pdf recipes/*.pdf

.PHONY: all recipes install docker clean
