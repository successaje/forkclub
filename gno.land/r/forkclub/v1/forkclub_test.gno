package forkclub

import (
	"strconv"
	"strings"
	"testing"

	"gno.land/p/forkclub/policy/v0"
	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"

	"gno.land/r/forkclub/commons/v1"
)

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
	carol = testutils.TestAddress("carol")
	dave  = testutils.TestAddress("dave")
)

func contains(t *testing.T, haystack, needle string) {
	t.Helper()
	if !strings.Contains(haystack, needle) {
		t.Errorf("expected to find %q in:\n%s", needle, haystack)
	}
}

func lacks(t *testing.T, haystack, needle string) {
	t.Helper()
	if strings.Contains(haystack, needle) {
		t.Errorf("did not expect %q in:\n%s", needle, haystack)
	}
}

func id(n uint64) string { return strconv.FormatUint(n, 10) }

func TestForkKeepsTheConversation(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "builders", "Gno builders", "")
	welcome := commons.Append(cross(cur), "club:builders", "builders", "", 0, "Welcome to the builders club")
	price := commons.Append(cross(cur), "club:builders", "builders", "", 0, "GNOT price talk")

	testing.SetRealm(testing.NewUserRealm(bob))
	reply := commons.Append(cross(cur), "club:builders", "builders", "", welcome, "Glad to be here")

	// The moderator hides the price thread in her club.
	testing.SetRealm(testing.NewUserRealm(alice))
	Label(cross(cur), "builders", price, policy.LabelHide, "off topic here")
	uassert.Equal(t, "hide", Verdict("builders", price))

	page := Render("c/builders")
	contains(t, page, "Welcome to the builders club")
	lacks(t, page, "GNOT price talk")
	contains(t, page, "This lens hid 1 thread on this page.")

	// Bob forks without inheriting labels: the hidden thread is back.
	testing.SetRealm(testing.NewUserRealm(bob))
	Fork(cross(cur), "builders", "builders-unfiltered", "Builders, unfiltered", false)
	uassert.Equal(t, "show", Verdict("builders-unfiltered", price))
	fork := Render("c/builders-unfiltered")
	contains(t, fork, "GNOT price talk")
	contains(t, fork, "Welcome to the builders club")
	contains(t, fork, "forked from [Gno builders](/r/forkclub/v1:c/builders)")

	// A post written in the fork reaches the original club too.
	testing.SetRealm(testing.NewUserRealm(carol))
	commons.Append(cross(cur), "club:builders", "builders-unfiltered", "", 0, "Hello from the fork")
	contains(t, Render("c/builders"), "Hello from the fork")

	// The thread page shows the reply, and the hidden page explains itself.
	thread := Render("c/builders/t/" + id(welcome))
	contains(t, thread, "Glad to be here")
	contains(t, thread, "reply to [\\#"+id(welcome)+"]("+commons.PostURL(welcome)+")")
	uassert.True(t, reply > welcome)
	hidden := Render("c/builders/hidden")
	contains(t, hidden, "off topic here")
	contains(t, hidden, "GNOT price talk")

	tree := Render("c/builders-unfiltered/tree")
	contains(t, tree, "[Gno builders](/r/forkclub/v1:c/builders)")
	contains(t, tree, "**[Builders, unfiltered](/r/forkclub/v1:c/builders-unfiltered)** (you are here)")

	log := Render("c/builders/log")
	contains(t, log, "`label hide`")
	contains(t, log, "`create`")
}

func TestInheritedLabelsStopAtTheFork(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "inherit", "Inherit test", "")
	spam := commons.Append(cross(cur), "club:inherit", "inherit", "", 0, "Buy my token")
	later := commons.Append(cross(cur), "club:inherit", "inherit", "", 0, "Labelled after the fork")
	Label(cross(cur), "inherit", spam, policy.LabelSpam, "")

	testing.SkipHeights(1)
	testing.SetRealm(testing.NewUserRealm(carol))
	Fork(cross(cur), "inherit", "inherit-child", "", true)
	uassert.Equal(t, "hide", Verdict("inherit-child", spam), "labels before the fork are inherited")

	testing.SkipHeights(1)
	testing.SetRealm(testing.NewUserRealm(alice))
	Label(cross(cur), "inherit", later, policy.LabelHide, "")
	uassert.Equal(t, "hide", Verdict("inherit", later))
	uassert.Equal(t, "show", Verdict("inherit-child", later), "labels after the fork are not inherited")

	testing.SetRealm(testing.NewUserRealm(carol))
	SetInheritLabels(cross(cur), "inherit-child", false)
	uassert.Equal(t, "show", Verdict("inherit-child", spam))
}

func TestOnlyModeratorsModerate(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "modtest", "", "")
	p := commons.Append(cross(cur), "club:modtest", "modtest", "", 0, "A post")
	other := commons.Append(cross(cur), "club:elsewhere", "", "", 0, "Another family")

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "only a moderator", func() {
		Label(cross(cur), "modtest", p, policy.LabelHide, "")
	})
	uassert.AbortsContains(t, cur, "only a moderator", func() {
		SetPolicy(cross(cur), "modtest", "named")
	})

	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "another family", func() {
		Label(cross(cur), "modtest", other, policy.LabelHide, "")
	})
	uassert.AbortsContains(t, cur, "unknown label kind", func() {
		Label(cross(cur), "modtest", p, "delete", "")
	})
	uassert.AbortsContains(t, cur, "at least one moderator", func() {
		RemoveModerator(cross(cur), "modtest", alice)
	})
	AddModerator(cross(cur), "modtest", bob)

	testing.SetRealm(testing.NewUserRealm(bob))
	Label(cross(cur), "modtest", p, policy.LabelOffTopic, "")
	uassert.Equal(t, "collapse", Verdict("modtest", p))
	Unlabel(cross(cur), "modtest", p, policy.LabelOffTopic)
	uassert.Equal(t, "show", Verdict("modtest", p))

	uassert.AbortsContains(t, cur, "invalid id", func() {
		NewClub(cross(cur), "No Caps", "", "")
	})
	uassert.AbortsContains(t, cur, "already exists", func() {
		NewClub(cross(cur), "modtest", "", "")
	})
}

func TestPolicies(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "policytest", "", "")
	p := commons.Append(cross(cur), "club:policytest", "policytest", "", 0, "Posted by an unnamed author")

	SetPolicy(cross(cur), "policytest", "named")
	uassert.Equal(t, "hide", Verdict("policytest", p))

	SetPolicy(cross(cur), "policytest", "allowlist")
	SetParam(cross(cur), "policytest", "addrs", alice.String())
	uassert.Equal(t, "show", Verdict("policytest", p))
	uassert.AbortsContains(t, cur, "unknown policy", func() {
		SetPolicy(cross(cur), "policytest", "nope")
	})

	// A policy that panics on every sample is refused at registration.
	uassert.AbortsContains(t, cur, "panicked on sample posts", func() {
		RegisterPolicy(cross(cur), "always-panics", func(policy.Post, policy.Context) policy.Visibility {
			panic("broken")
		}, "gno.land/p/demo/broken", "Always panics")
	})

	// A policy that panics only on some posts fails open on them.
	RegisterPolicy(cross(cur), "fragile", func(p policy.Post, c policy.Context) policy.Visibility {
		if strings.Contains(p.Body, "boom") {
			panic("boom")
		}
		return policy.Open(p, c)
	}, "gno.land/p/demo/fragile", "Panics on posts that say boom")
	uassert.AbortsContains(t, cur, "already registered", func() {
		RegisterPolicy(cross(cur), "fragile", policy.Open, "gno.land/p/demo/fragile", "dup")
	})

	SetPolicy(cross(cur), "policytest", "fragile")
	testing.SkipHeights(1)
	boom := commons.Append(cross(cur), "club:policytest", "policytest", "", 0, "this says boom")
	uassert.Equal(t, "show", Verdict("policytest", boom))
	contains(t, Render("c/policytest/t/"+id(boom)), "policy failed on this post, so only its labels decided")

	pols := Render("policies")
	contains(t, pols, "`fragile`")
	contains(t, pols, "`min-age`")
	contains(t, pols, "](/p/forkclub/policy/v0$source)")
}

func TestAnchorDiscussions(cur realm, t *testing.T) {
	anchor := GovPrefix + "21"
	testing.SetRealm(testing.NewUserRealm(dave))
	root := commons.Append(cross(cur), AnchorPrefix+anchor, "", anchor, 0, "Should we add these validators?")

	page := Render("a?anchor=gno.land%2Fr%2Fgov%2Fdao%3A21")
	contains(t, page, "# GovDAO proposal \\#21")
	contains(t, page, "Should we add these validators?")
	contains(t, page, "[Open what this is about](/r/gov/dao:21)")

	gov := Render("gov")
	contains(t, gov, "GovDAO is not available on this chain.")
	contains(t, Render("gov/open?id=21"), "Should we add these validators?")

	uassert.AbortsContains(t, cur, "no moderators", func() {
		Label(cross(cur), AnchorPrefix+anchor, root, policy.LabelHide, "")
	})

	testing.SetRealm(testing.NewUserRealm(bob))
	Fork(cross(cur), AnchorPrefix+anchor, "dao21-strict", "Proposal 21, strict", false)
	Label(cross(cur), "dao21-strict", root, policy.LabelOffTopic, "")
	uassert.Equal(t, "collapse", Verdict("dao21-strict", root))
	uassert.Equal(t, "show", Verdict(AnchorPrefix+anchor, root))
	contains(t, Render("a/tree?anchor=gno.land%2Fr%2Fgov%2Fdao%3A21"), "Proposal 21, strict")

	embed := Embed(anchor, 5)
	contains(t, embed, "<gno-foreign")
	contains(t, embed, "Should we add these validators?")
	contains(t, embed, "[Open in Fork Club](/r/forkclub/v1:a?anchor=gno.land%2Fr%2Fgov%2Fdao%3A21)")
}

func TestPagesRender(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "pages", "Pages", "")
	p := commons.Append(cross(cur), "club:pages", "pages", "", 0, "# Heading attempt\n\n<gno-form exec=\"Fork\"></gno-form>")

	home := Render("")
	contains(t, home, "# Fork Club")
	contains(t, home, "[Pages](/r/forkclub/v1:c/pages)")

	thread := Render("c/pages/t/" + id(p))
	contains(t, thread, `\<gno-form`)
	lacks(t, thread, "\n<gno-form")
	contains(t, thread, `\# Heading attempt`)
	contains(t, thread, "[Moderate](/r/forkclub/v1:c/pages/mod/"+id(p)+")")
	contains(t, thread, "/r/forkclub/commons/v1:compose?family=club%3Apages&club=pages&parent="+id(p))

	contains(t, Render("c/pages/fork"), `<gno-form exec="Fork"`)
	contains(t, Render("c/pages/mod/"+id(p)), `<gno-form exec="Label"`)
	contains(t, Render("new"), `<gno-form exec="NewClub"`)
	contains(t, Render("u/"+alice.String()), "Heading attempt")
	contains(t, Render("c/missing"), "Club not found")
	contains(t, Render("c/pages/t/999999"), "Thread not found")
}

func TestHomeListsForksAndLenses(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "homeroot", "Home root", "")
	commons.Append(cross(cur), "club:homeroot", "homeroot", "", 0, "First")
	testing.SetRealm(testing.NewUserRealm(bob))
	Fork(cross(cur), "homeroot", "homefork-a", "Home fork A", false)
	Fork(cross(cur), "homefork-a", "homefork-b", "Home fork B", false)

	home := Render("")
	contains(t, home, "[Home root](/r/forkclub/v1:c/homeroot) · 1 thread · 3 lenses")
	contains(t, home, "[Home fork B](/r/forkclub/v1:c/homefork-b) forked from [Home fork A](/r/forkclub/v1:c/homefork-a)")
	uassert.True(t, len(recentForks) <= maxRecentForks)
}

func TestReadAPIAndShownElsewhere(cur realm, t *testing.T) {
	testing.SkipHeights(commons.RateWindow)
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "apiclub", "API club", "")
	root := commons.Append(cross(cur), "club:apiclub", "apiclub", "", 0, "Root post")
	testing.SetRealm(testing.NewUserRealm(bob))
	spam := commons.Append(cross(cur), "club:apiclub", "apiclub", "", root, "Buy now")

	testing.SetRealm(testing.NewUserRealm(alice))
	Label(cross(cur), "apiclub", spam, policy.LabelSpam, "ads")
	testing.SetRealm(testing.NewUserRealm(carol))
	Fork(cross(cur), "apiclub", "apiclub-open", "API club, open", false)

	info := ClubInfo("apiclub")
	uassert.Equal(t, "API club", info.Name)
	uassert.Equal(t, 2, info.Lenses)
	uassert.Equal(t, 1, info.Threads)
	uassert.Equal(t, 2, len(Lenses("apiclub-open")))

	threads := ClubThreads("apiclub", 0, 10)
	uassert.Equal(t, 1, len(threads))
	uassert.Equal(t, root, threads[0].ID)

	posts, next := ThreadPosts("apiclub", root, 0, 0)
	uassert.Equal(t, uint64(0), next)
	uassert.Equal(t, 2, len(posts))
	uassert.Equal(t, "hide", posts[1].Verdict)
	uassert.Equal(t, "spam (ads)", posts[1].Reasons)
	uassert.Equal(t, 1, len(posts[1].ShownIn))
	uassert.Equal(t, "apiclub-open", posts[1].ShownIn[0])
	uassert.Equal(t, 1, posts[1].Depth)
	open, _ := ThreadPosts("apiclub-open", root, 0, 0)
	uassert.Equal(t, "show", open[1].Verdict)

	thread := Render("c/apiclub/t/" + id(root))
	contains(t, thread, "Shown in [API club, open](/r/forkclub/v1:c/apiclub-open/t/"+id(root)+").")
	contains(t, Render("c/apiclub/hidden"), "shown in [API club, open]")

	tree := Render("c/apiclub-open/tree")
	contains(t, tree, "![Fork tree of this conversation](data:image/svg+xml;base64,")
	contains(t, PolicyNames()[0], "allowlist")
}

func TestLabelAndLogGetters(cur realm, t *testing.T) {
	testing.SkipHeights(commons.RateWindow)
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "getters", "", "")
	a := commons.Append(cross(cur), "club:getters", "getters", "", 0, "A")
	b := commons.Append(cross(cur), "club:getters", "getters", "", 0, "B")
	Label(cross(cur), "getters", b, policy.LabelPin, "")
	Label(cross(cur), "getters", a, policy.LabelSpam, "bot")
	Label(cross(cur), "getters", a, policy.LabelOffTopic, "")

	labels := ClubLabels("getters")
	uassert.Equal(t, 3, len(labels))
	uassert.Equal(t, a, labels[0].Post)
	uassert.Equal(t, "spam", labels[0].Kind)
	uassert.Equal(t, "bot", labels[0].Reason)
	uassert.Equal(t, a, labels[1].Post)
	uassert.Equal(t, b, labels[2].Post)
	uassert.Equal(t, "pin", labels[2].Kind)

	log := ClubLog("getters", 2)
	uassert.Equal(t, 2, len(log))
	uassert.Equal(t, "label off-topic", log[0].Action)
	uassert.Equal(t, 0, len(ClubLabels("anchor:something")))
}

func TestJSONAPI(cur realm, t *testing.T) {
	testing.SkipHeights(commons.RateWindow)
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "jsonclub", "JSON \"club\"", "")
	root := commons.Append(cross(cur), "club:jsonclub", "jsonclub", "", 0, "Line one\nwith \"quotes\" and \\ backslash")
	Label(cross(cur), "jsonclub", root, policy.LabelPin, "welcome")

	club := Render("api/club?club=jsonclub")
	contains(t, club, `"id":"jsonclub"`)
	contains(t, club, `"name":"JSON \"club\""`)
	contains(t, club, `"lenses":1`)

	threads := Render("api/threads?club=jsonclub")
	contains(t, threads, `"id":"`+id(root)+`"`)
	contains(t, threads, `"excerpt":"Line one"`)
	lacks(t, threads, `"bodyPct"`)
	contains(t, threads, `"pinned":true`)

	thread := Render("api/thread?club=jsonclub&post=" + id(root))
	contains(t, thread, `"verdict":"show"`)
	contains(t, thread, `"bodyPct":"Line%20one%0Awith%20%22quotes%22%20and%20%5C%20backslash"`)
	contains(t, Render("api/labels?club=jsonclub"), `"kind":"pin"`)
	contains(t, Render("api/log?club=jsonclub&n=5"), `"action":"label pin"`)
	contains(t, Render("api/policies"), `"name":"open"`)
	contains(t, Render("api/club?club=missing"), `{"error":"club not found"}`)
	contains(t, Render("api/compose?club=jsonclub&parent=7"),
		`{"realm":"gno.land/r/forkclub/commons/v1","func":"Append","args":["club:jsonclub","jsonclub","","7"]}`)
	contains(t, Render("api/club?club=anchor%3Agno.land%2Fr%2Fgov%2Fdao%3A5"), `"anchor":"gno.land/r/gov/dao:5"`)
	contains(t, Render("api/home"), `"active":[`)
	uassert.Equal(t, `"a\u0001b"`, jsonString("a\x01b"))
}
