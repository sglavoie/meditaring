#!/bin/sh
# Fails when a page or the stylesheet refers to a local file that website/public doesn't have,
# such as media that scripts/record-demo.sh hasn't recorded yet, or links to a #fragment that the
# target page has no id for. Then checks the languages: every page in English, French (fr/) and
# Spanish (es/) has the other two, says its language, links to all three with hreflang and from
# the footer's language switch, and is in the sitemap; French has its narrow no-break spaces.
# Runs before every deploy and on pull requests that touch website/.
set -eu
cd "$(dirname "$0")/../website/public"

missing=0
REFS="$(mktemp)" PAGES="$(mktemp)"
trap 'rm -f "$REFS" "$PAGES"' EXIT

# A root-relative path's file: "/support/" is /support/index.html. A relative one is looked for
# beside the file that refers to it, the second argument.
file_for() {
    case "$1" in
        /*) path=".${1%%[?#]*}" ;;
        *) path="$(dirname "$2")/${1%%[?#]*}" ;;
    esac
    case "$path" in */) path="${path}index.html" ;; esac
    printf '%s\n' "$path"
}

# Pages: src, href and poster attributes, and every candidate of a srcset ("url [descriptor]",
# separated by commas). Local references, root-relative or relative, and same-page #fragments are
# checked; other sites' (a scheme or //) aren't.
find . -name '*.html' >"$PAGES"
while IFS= read -r page; do
    {
        grep -oE '(src|href|poster)="[^"]*"' "$page" | sed -E 's/^[a-z]+="//; s/"$//'
        grep -oE 'srcset="[^"]*"' "$page" | sed -E 's/^srcset="//; s/"$//' | tr ',' '\n' | awk 'NF { print $1 }'
    } >"$REFS" || true
    while IFS= read -r ref; do
        case "$ref" in
            "" | //* | *:*) continue ;;
            "#"*) target="$page" ;;
            *) target="$(file_for "$ref" "$page")" ;;
        esac
        if [ ! -f "$target" ]; then
            echo "Missing: $ref (in $page)" >&2
            missing=1
            continue
        fi
        case "$ref" in
            *"#"?*)
                fragment="${ref#*#}"
                case "$target" in
                    *.html)
                        if ! grep -qF "id=\"$fragment\"" "$target"; then
                            echo "No id \"$fragment\" in $target: $ref (in $page)" >&2
                            missing=1
                        fi
                        ;;
                esac
                ;;
        esac
    done <"$REFS"
done <"$PAGES"

# The stylesheets' url()s, whether quoted or not.
find . -name '*.css' >"$PAGES"
while IFS= read -r sheet; do
    grep -oE 'url\([^)]*\)' "$sheet" | sed -E "s/^url\\(//; s/\\)\$//; s/^[[:space:]]*['\"]?//; s/['\"]?[[:space:]]*\$//" >"$REFS" || true
    while IFS= read -r ref; do
        case "$ref" in "" | //* | *:*) continue ;; esac
        if [ ! -f "$(file_for "$ref" "$sheet")" ]; then
            echo "Missing: $ref (in $sheet)" >&2
            missing=1
        fi
    done <"$REFS"
done <"$PAGES"

[ "$missing" = 0 ] && echo "Every local file and #fragment the website refers to exists."

# Languages. A page's language is its first folder, fr/ or es/, or English at the root; "rest" is
# its path below that ("privacy/"), the same in every language.
SITE="https://meditaring.sglavoie.com/"
LANGS="en fr es"
languages=0
fail() {
    echo "$1" >&2
    languages=1
}
prefix_of() { [ "$1" = en ] && printf '' || printf '%s/' "$1"; }

find . -name '*.html' | sort >"$PAGES"
while IFS= read -r page; do
    path="${page#./}"
    case "$path" in
        fr/* | es/*) lang="${path%%/*}" rest="${path#*/}" ;;
        *) lang=en rest="$path" ;;
    esac
    grep -q "<html lang=\"$lang\">" "$page" || fail "Not <html lang=\"$lang\">: $page"
    grep -q 'class="languages"' "$page" || fail "No footer language switch: $page"
    case "$rest" in 404.html) continue ;; esac
    rest="${rest%index.html}"

    for other in $LANGS; do
        counterpart="./$(prefix_of "$other")${rest}index.html"
        [ -f "$counterpart" ] || fail "No $other version of $page: $counterpart"
    done

    # hreflang: exactly en, fr, es and x-default (English), to this page in each language.
    expected="$(for other in $LANGS; do printf '%s %s%s%s\n' "$other" "$SITE" "$(prefix_of "$other")" "$rest"; done
        printf 'x-default %s%s\n' "$SITE" "$rest")"
    found="$(grep -oE '<link rel="alternate" hreflang="[^"]*" href="[^"]*"' "$page" | sed -E 's/.*hreflang="([^"]*)" href="([^"]*)"/\1 \2/')"
    [ "$found" = "$expected" ] || fail "hreflang links in $page should be, in order:
$expected
but are:
$found"
    grep -q "<link rel=\"canonical\" href=\"$SITE$(prefix_of "$lang")$rest\"" "$page" || fail "Canonical isn't $SITE$(prefix_of "$lang")$rest: $page"

    # The footer's switch: this page in each language, the current one marked.
    switch="$(sed -n '/<nav class="languages"/,/<\/nav>/p' "$page")"
    for other in $LANGS; do
        printf '%s\n' "$switch" | grep -q "<a href=\"/$(prefix_of "$other")$rest\" hreflang=\"$other\" lang=\"$other\"" ||
            fail "Language switch in $page has no link to /$(prefix_of "$other")$rest"
    done
    printf '%s\n' "$switch" | grep -q "hreflang=\"$lang\" lang=\"$lang\" aria-current=\"page\"" ||
        fail "Language switch in $page doesn't mark $lang as current"

    grep -q "<loc>$SITE$(prefix_of "$lang")$rest</loc>" sitemap.xml || fail "Not in sitemap.xml: $SITE$(prefix_of "$lang")$rest"
done <"$PAGES"

# Every address in the sitemap is a page here.
grep -oE "(<loc>|href=\")${SITE}[^<\"]*" sitemap.xml | sed -E "s#^(<loc>|href=\")$SITE#/#" | sort -u >"$REFS"
while IFS= read -r ref; do
    [ -f "$(file_for "$ref" sitemap.xml)" ] || fail "sitemap.xml lists $ref, which isn't a page"
done <"$REFS"

# French: a narrow no-break space (U+202F) before : ; ? ! and inside « », never an ordinary or
# no-break space and never none. Outside tags only, so URLs and attributes don't count, except
# the title and descriptions, which are read.
NNBSP="$(printf '\342\200\257')" NBSP="$(printf '\302\240')"
find fr -name '*.html' | sort >"$PAGES"
while IFS= read -r page; do
    text="$(tr '\n' ' ' <"$page" | sed -E '
        s/<meta[[:space:]]+(name|property)="(description|og:title|og:description|og:image:alt)"[[:space:]]+content="([^"]*)"[^>]*>/ \3 /g
        s/<[^>]*>/ /g')"
    bad="$(printf '%s\n' "$text" | grep -oE ".{0,30}(( |$NBSP)[:;?!]|[[:alpha:]’»)][:;?!]|«( |$NBSP)|( |$NBSP)»|«[^$NNBSP]|[^$NNBSP]»).{0,10}" || true)"
    [ -z "$bad" ] || fail "French spacing in $page (U+202F before : ; ? ! and inside « »):
$bad"
done <"$PAGES"

[ "$languages" = 0 ] && echo "Every page is in English, French and Spanish, with hreflang links, a language switch and a sitemap entry."
[ "$missing" = 0 ] && [ "$languages" = 0 ]
