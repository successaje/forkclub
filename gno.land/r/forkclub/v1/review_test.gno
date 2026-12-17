package forkclub

// Tests for the issues found in the pre-deploy review.

import (
	"strconv"
	"strings"
	"testing"

	"gno.land/p/forkclub/policy/v0"
	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"

	"gno.land/r/forkclub/commons/v1"
)

// Crafted anchors cannot put a form or a heading on the page.
func TestAnchorInjectionIsRejected(cur realm, t *testing.T) {
	for _, path := range []string{
		"a?anchor=x%0A%0A%3Cgno-form%20exec%3D%22AddModerator%22%3E",
		"a/fork?anchor=x%0A%0A%3Cgno-form%20exec%3D%22SetPolicy%22%3E",
		"a?anchor=x%20y",
	} {
		page := Render(path)
		lacks(t, page, "<gno-form exec=\"AddModerator\"")
		lacks(t, page, "<gno-form exec=\"SetPolicy\"")
		contains(t, page, "No discussion selected")
	}
	contains(t, Render("api/club?club=anchor%3Ax%0Ay"), `{"error":"club not found"}`)
	uassert.PanicsContains(t, cur, "invalid anchor", func() { Embed("x\ny", 3) })
}

// Names and reasons cannot carry control characters or break headings.
func TestTextIsCleaned(cur realm, t *testing.T) {
	testing.SkipHeights(commons.RateWindow)
	testing.SetRealm(testing.NewUserRealm(alice))
	uassert.AbortsContains(t, cur, "control characters", func() {
		NewClub(cross(cur), "badname", "a\x01b", "")
	})
	NewClub(cross(cur), "cleanname", "  Spaced \n\n # name‮  ", "")
	uassert.Equal(t, "Spaced # name", ClubInfo("cleanname").Name)
	contains(t, Render("c/cleanname"), "# Spaced \\# name")
}

// Policy sources must be plain package paths, never the built-in one.
func TestPolicySourceIsValidated(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	for _, src := range []string{
		"gno.land/p/x)\n\n<gno-form exec=\"AddModerator\">",
		"gno.land/p/../r/evil",
		"gno.land/r/realm",
		BuiltinSource,
	} {
		uassert.AbortsContains(t, cur, "source", func() {
			RegisterPolicy(cross(cur), "src-test", policy.Open, src, "test")
		}, src)
	}
}

// A fork's custom policy never runs on its parent's pages, and a broken
// policy falls back to the moderators' labels.
func TestCustomPoliciesStayInTheirClub(cur realm, t *testing.T) {
	testing.SkipHeights(commons.RateWindow)
	testing.SetRealm(testing.NewUserRealm(alice))
	RegisterPolicy(cross(cur), "always-show", func(p policy.Post, c policy.Context) policy.Visibility {
		return policy.Show
	}, "gno.land/p/demo/alwaysshow", "Shows everything")
	RegisterPolicy(cross(cur), "boom-on-spam", func(p policy.Post, c policy.Context) policy.Visibility {
		if strings.Contains(p.Body, "boom") {
			panic("boom")
		}
		return policy.Open(p, c)
	}, "gno.land/p/demo/boom", "Panics on boom")

	NewClub(cross(cur), "victim", "Victim", "")
	root := commons.Append(cross(cur), "club:victim", "victim", "", 0, "Root")
	spam := commons.Append(cross(cur), "club:victim", "victim", "", root, "boom spam")
	Label(cross(cur), "victim", spam, policy.LabelSpam, "")

	testing.SetRealm(testing.NewUserRealm(bob))
	Fork(cross(cur), "victim", "aaa-custom", "Custom fork", false)
	SetPolicy(cross(cur), "aaa-custom", "always-show")
	Fork(cross(cur), "victim", "zzz-builtin", "Built-in fork", false)

	posts, _ := ThreadPosts("victim", root, 0, 0)
	uassert.Equal(t, "hide", posts[1].Verdict)
	uassert.Equal(t, 1, len(posts[1].ShownIn), "only the built-in fork is consulted")
	uassert.Equal(t, "zzz-builtin", posts[1].ShownIn[0])

	// The victim switches to the panicking policy: labels still apply.
	testing.SetRealm(testing.NewUserRealm(alice))
	SetPolicy(cross(cur), "victim", "boom-on-spam")
	uassert.Equal(t, "hide", Verdict("victim", spam), "a failing policy cannot un-hide spam")
	contains(t, Render("c/victim/t/"+id(root)), "only its labels decided")

	pols := Render("policies")
	contains(t, pols, "`always-show` (unverified)")
	contains(t, Render("c/aaa-custom"), "unverified source")
}

// Editing a parent's label keeps it inherited; labels added after the fork
// in the same block are not inherited.
func TestInheritanceSurvivesEdits(cur realm, t *testing.T) {
	testing.SkipHeights(commons.RateWindow)
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "edits", "", "")
	p := commons.Append(cross(cur), "club:edits", "edits", "", 0, "spammy")
	q := commons.Append(cross(cur), "club:edits", "edits", "", 0, "later")
	Label(cross(cur), "edits", p, policy.LabelSpam, "first reason")

	testing.SetRealm(testing.NewUserRealm(carol))
	Fork(cross(cur), "edits", "edits-child", "", true)

	testing.SetRealm(testing.NewUserRealm(alice))
	Label(cross(cur), "edits", p, policy.LabelSpam, "edited reason")
	Label(cross(cur), "edits", q, policy.LabelHide, "same block, after the fork")
	uassert.Equal(t, "hide", Verdict("edits-child", p), "an edited label stays inherited")
	uassert.Equal(t, "show", Verdict("edits-child", q), "a label after the fork is not inherited")
}

// Pinned threads lead the first page even when they are old.
func TestPinsStayOnTop(cur realm, t *testing.T) {
	testing.SkipHeights(commons.RateWindow)
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "pins", "", "")
	first := commons.Append(cross(cur), "club:pins", "pins", "", 0, "Read me first")
	for i := 0; i < 25; i++ {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("pinposter" + strconv.Itoa(i/commons.RateMax))))
		commons.Append(cross(cur), "club:pins", "pins", "", 0, "Thread "+strconv.Itoa(i))
	}
	testing.SetRealm(testing.NewUserRealm(alice))
	Label(cross(cur), "pins", first, policy.LabelPin, "")
	threads := ClubThreads("pins", 0, 20)
	uassert.Equal(t, first, threads[0].ID)
	uassert.True(t, threads[0].Pinned)
	for _, th := range threads[1:] {
		uassert.True(t, th.ID != first, "a pinned thread is listed once")
	}
	Unlabel(cross(cur), "pins", first, policy.LabelPin)
	uassert.True(t, ClubThreads("pins", 0, 20)[0].ID != first)
}

// Long threads page; the page never renders more than MaxThreadPage posts.
func TestThreadPagesInTheLens(cur realm, t *testing.T) {
	testing.SkipHeights(commons.RateWindow)
	testing.SetRealm(testing.NewUserRealm(alice))
	NewClub(cross(cur), "paged", "", "")
	root := commons.Append(cross(cur), "club:paged", "paged", "", 0, "Root")
	for i := 0; i < 3; i++ {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("pager" + strconv.Itoa(i))))
		for j := 0; j < commons.RateMax; j++ {
			commons.Append(cross(cur), "club:paged", "paged", "", root, "reply "+strconv.Itoa(i*10+j))
		}
	}
	page := Render("c/paged/t/" + id(root))
	contains(t, page, "Newer replies →")
	uassert.Equal(t, MaxThreadPage, strings.Count(page, "\n---\n"))

	posts, next := ThreadPosts("paged", root, 0, 10)
	uassert.Equal(t, 10, len(posts))
	uassert.True(t, next != 0)
	rest := 0
	for next != 0 {
		var page []PostView
		page, next = ThreadPosts("paged", root, next, 10)
		rest += len(page)
	}
	uassert.Equal(t, 30-9, rest, "every reply is reachable")

	js := Render("api/thread?club=paged&post=" + id(root) + "&n=5")
	contains(t, js, `"next":"`)
	contains(t, js, `"bodyPct":"Root"`)
}

// "021" is not proposal 21.
func TestGovIDIsCanonical(t *testing.T) {
	_, ok := govID(GovPrefix + "021")
	uassert.False(t, ok)
	_, ok = govID(GovPrefix + "+21")
	uassert.False(t, ok)
	n, ok := govID(GovPrefix + "21")
	uassert.True(t, ok)
	uassert.Equal(t, int64(21), n)
	uassert.Equal(t, "Discussion: "+GovPrefix+"021", displayName(anchorRoot(GovPrefix+"021")))
}

// Bodies survive the JSON encoding, including quotes, percent signs and
// non-ASCII text.
func TestPercentEncodedBodies(t *testing.T) {
	uassert.Equal(t, "a%22b%5Cc%0Ad%25e%C3%A9", percentEncode("a\"b\\c\nd%eé"))
	uassert.Equal(t, "100%2541", percentEncode("100%41"))
}

// A host app can embed a moderated lens.
func TestEmbedClub(cur realm, t *testing.T) {
	testing.SkipHeights(commons.RateWindow)
	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("embedder")))
	NewClub(cross(cur), "embedded", "Embedded", "")
	p := commons.Append(cross(cur), "club:embedded", "embedded", "", 0, "Visible thread")
	q := commons.Append(cross(cur), "club:embedded", "embedded", "", 0, "Hidden thread")
	Label(cross(cur), "embedded", q, policy.LabelHide, "")
	out := EmbedClub("embedded", 5)
	contains(t, out, "Visible thread")
	lacks(t, out, "Hidden thread")
	uassert.True(t, p != 0)
}
