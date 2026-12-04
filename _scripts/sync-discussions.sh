#!/usr/bin/env bash
# sync_discussions.sh -- run from the repo root after pushing.
# Needs: gh (authenticated, "repo" scope), jq, sha1sum.
# Handy: git config alias.pp '!git push && ./sync_discussions.sh'
# Limitation: only single-line `title:` / `description:` values (no `>` or `|` blocks).
# Docs: https://cli.github.com/manual/gh_api
set -euo pipefail

SITE="https://ckardaris.github.io"
CATEGORY="Post Discussions"
read -r OWNER NAME < <(gh repo view --json owner,name --jq '"\(.owner.login) \(.name)"')
## Fetch all discussions once (docs: https://cli.github.com/manual/gh_api)
DISCUSSIONS=$(gh api graphql --paginate -F owner="$OWNER" -F name="$NAME" -f query='
query($owner:String!,$name:String!,$endCursor:String){
    repository(owner:$owner,name:$name){
        discussions(first:100,after:$endCursor){
            nodes{id title body}
            pageInfo{hasNextPage endCursor}
        }
    }
}' --jq '.data.repository.discussions.nodes[]' | jq -s '.')

POST_ID_MAP="_scripts/data/post_id_map.yml"

# Usage: discussion_found TITLE SHA1
# Returns 0 on success; 1 on failure;
discussion_found ()
{
    local res="$(jq -e --arg t "$1" --arg s "<!-- sha1: $2 -->" 'any(.[]; .title == $t and (.body | contains($s)))' <<<"$DISCUSSIONS")"
    [[ "$res" == "true" ]]
}

# Repository id and category id (docs: https://docs.github.com/en/graphql/guides/using-the-graphql-api-for-discussions)
META=$(gh api graphql -F owner="$OWNER" -F name="$NAME" -f query='
    query($owner:String!,$name:String!){
        repository(owner:$owner,name:$name){
            id discussionCategories(first:50){nodes{id name}}
        }
    }')
REPO_ID=$(jq -r '.data.repository.id' <<<"$META")
CATEGORY_ID=$(jq -r --arg c "$CATEGORY" \
    '.data.repository.discussionCategories.nodes[] | select(.name==$c) | .id' <<<"$META")

# Usage: discussion_create TITLE BODY
discussion_create ()
{
    local id
    # Create the discussion
    id=$(gh api graphql -f query='
        mutation($r:ID!,$c:ID!,$t:String!,$b:String!){
            createDiscussion(input:{repositoryId:$r,categoryId:$c,title:$t,body:$b}){discussion{id}}
        }' -f r="$REPO_ID" -f c="$CATEGORY_ID" -f t="$1" -f b="$2" --jq '.data.createDiscussion.discussion.id')

    # Remove the automatic upvote from the author
    gh api graphql -f query='
        mutation($id:ID!){
            removeUpvote(input:{subjectId:$id}){subject{... on Discussion{id}}}
        }' -f id="$id" >/dev/null
}

# Usage: front_matter_get FILE KEY  -> prints the front matter value (yq docs: https://mikefarah.gitbook.io/yq/)
front_matter_get ()
{
    sed -n '2,/^---$/{/^---$/!p}' "$1" | yq ".$2 // \"\""
}

gql ()
{
    gh api graphql "$@"
}

for file in blog/_posts/*; do
    name=$(basename "$file")
    # YYYY-MM-DD-rest.ext -> blog/YYYY/MM/DD/rest.html
    url="$(sed -E 's|^([0-9]{4})-([0-9]{2})-([0-9]{2})-(.*)\.[^.]+$|blog/\1/\2/\3/\4.html|' <<<"$name")"
    title=$(u="/${url%.html}" yq '.[env(u)].title // ""' "$POST_ID_MAP")
    description=$(front_matter_get "$file" description)
    sha1=$(printf %s "$title" | sha1sum | cut -d' ' -f1)

    if ! discussion_found "$title" "$sha1"; then
        echo Creating discussion for $file.
        body=$(printf '# %s\n\n%s\n\n%s\n\n<!-- sha1: %s -->' "$title" "$description" "$SITE/$url" "$sha1")
        discussion_create "$title" "$body"
    fi
done
