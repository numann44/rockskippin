extends RefCounted
## One-time gold for a test build. OFF in the repository (GOLD = 0): the normal game never gives
## free gold. To hand a tester gold, set GOLD and a new ID in the working copy only while exporting
## that one APK, then revert this file (never commit it with GOLD > 0).
##
## The grant is paid once per ID: the save remembers the last ID it received (progress/test_grant),
## so reinstalling or updating the same build does not pay it again.

const GOLD := 0
const ID := ""
