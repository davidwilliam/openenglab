# Removes everything from /testbed/.git that is not reachable from HEAD, then reports what is left.
cd /testbed || exit 9
base=$1
git remote | while read r; do git remote remove "$r"; done
git stash clear
cur=$(git symbolic-ref -q HEAD)
git for-each-ref --format='%(refname)' | while read r; do
  [ "$r" = "$cur" ] && continue
  case $r in refs/tags/*) git merge-base --is-ancestor "$r^{commit}" HEAD 2>/dev/null && continue;; esac
  git update-ref -d "$r"
done
rm -f .git/FETCH_HEAD .git/ORIG_HEAD .git/MERGE_HEAD .git/CHERRY_PICK_HEAD
git reflog expire --expire=now --all; rm -rf .git/logs
git repack -a -d -q && git prune --expire=now
echo "remotes=$(git remote | wc -l)"
echo "beyond_head=$(git rev-list --all --not HEAD --count)"
echo "unreachable=$(git fsck --unreachable --no-reflogs 2>/dev/null | grep -c unreachable)"
echo "reflog=$(git reflog 2>/dev/null | wc -l)"
echo "stash=$(git stash list | wc -l)"
echo "above_base=$(git rev-list $base..HEAD --count)"
git merge-base --is-ancestor $base HEAD && echo base_in_head=1 || echo base_in_head=0
GIT_INDEX_FILE=/opt/p3/index0 git add -A 2>/dev/null; echo "tree=$(GIT_INDEX_FILE=/opt/p3/index0 git write-tree)"
