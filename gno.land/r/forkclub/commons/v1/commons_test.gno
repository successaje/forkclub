package commons

import (
	"strconv"
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"
)

var (
	alice = testutils.TestAddress("alice")
	bob   = testutils.TestAddress("bob")
	carol = testutils.TestAddress("carol")
)

func itoa(id uint64) string { return strconv.FormatUint(id, 10) }

func TestAppendAndRead(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Append(cross(cur), "club:test", "test", "", 0, "  Hello commons  ")

	p, ok := Get(id)
	uassert.True(t, ok)
	uassert.Equal(t, alice, p.Author)
	uassert.Equal(t, "Hello commons", p.Body)
	uassert.Equal(t, id, p.Root)
	uassert.Equal(t, 0, p.Depth)
	uassert.True(t, FirstSeen(alice) > 0)

	threads := FamilyThreads("club:test", 0, 10)
	uassert.Equal(t, 1, len(threads))
	uassert.Equal(t, id, threads[0].ID)

	posts, roots, _ := FamilyInfo("club:test")
	uassert.Equal(t, 1, posts)
	uassert.Equal(t, 1, roots)

	meta := AppendMeta(cross(cur), "club:test", "test", "", 0, "A poll", "kind=poll")
	m, _ := Get(meta)
	uassert.Equal(t, "kind=poll", m.Meta)
	uassert.Equal(t, "forkclub-commons/v1", Version)
}

func TestRepliesAndThreads(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	root := Append(cross(cur), "club:replies", "replies", "gno.land/r/gov/dao:21", 0, "Root")

	testing.SetRealm(testing.NewUserRealm(bob))
	r1 := Append(cross(cur), "club:replies", "fork-of-replies", "", root, "First reply")
	r2 := Append(cross(cur), "club:replies", "replies", "", r1, "Nested reply")
	r3 := Append(cross(cur), "club:replies", "replies", "", root, "Second direct reply")

	p, _ := Get(root)
	uassert.Equal(t, 2, p.Replies)
	uassert.Equal(t, 3, p.ThreadSize)

	nested, _ := Get(r2)
	uassert.Equal(t, root, nested.Root)
	uassert.Equal(t, 2, nested.Depth)
	uassert.Equal(t, r1, nested.Parent)
	uassert.Equal(t, "gno.land/r/gov/dao:21", nested.Anchor, "replies inherit the anchor")

	page, next := ThreadPage(root, 0, 10)
	uassert.Equal(t, 3, len(page))
	uassert.Equal(t, r1, page[0].ID)
	uassert.Equal(t, r2, page[1].ID)
	uassert.Equal(t, r3, page[2].ID)
	uassert.Equal(t, uint64(0), next)

	page, next = ThreadPage(root, 0, 2)
	uassert.Equal(t, 2, len(page))
	uassert.Equal(t, r2, next, "cursor points at the last post returned")
	page, next = ThreadPage(root, next, 2)
	uassert.Equal(t, 1, len(page))
	uassert.Equal(t, r3, page[0].ID)
	uassert.Equal(t, uint64(0), next)

	direct, _ := Replies(root, 0, 10)
	uassert.Equal(t, 2, len(direct))
	uassert.Equal(t, r3, direct[1].ID)

	uassert.Equal(t, 1, len(FamilyThreads("club:replies", 0, 10)), "replies are not threads")
	uassert.Equal(t, 3, len(AuthorPosts(bob, 0, 10)))
	uassert.Equal(t, r1, AuthorPosts(bob, r2, 10)[0].ID, "before excludes newer posts")

	uassert.AbortsContains(t, cur, "stay in its parent's family", func() {
		Append(cross(cur), "club:elsewhere", "", "", root, "Wrong family")
	})
}

// A flood of replies must not hide later replies: every page is reachable.
func TestFloodedThreadStaysReachable(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	root := Append(cross(cur), "club:flood", "", "", 0, "Root")
	for i := 0; i < 12; i++ {
		testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("flooder" + strconv.Itoa(i))))
		for j := 0; j < RateMax; j++ {
			Append(cross(cur), "club:flood", "", "", root, "spam")
		}
	}
	testing.SetRealm(testing.NewUserRealm(carol))
	real := Append(cross(cur), "club:flood", "", "", root, "The real reply")

	seen := 0
	found := false
	after := uint64(0)
	for {
		page, next := ThreadPage(root, after, MaxList)
		for _, p := range page {
			seen++
			if p.ID == real {
				found = true
			}
		}
		if next == 0 {
			break
		}
		after = next
	}
	uassert.Equal(t, 12*RateMax+1, seen)
	uassert.True(t, found, "the reply after the flood is reachable")
}

func TestValidation(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(carol))
	cases := []struct {
		name, family, club, anchor, msg string
	}{
		{"empty family", " ", "", "", "invalid family"},
		{"newline in family", "club:a\nb", "", "", "invalid family"},
		{"space in anchor", "club:v", "", "two words", "invalid anchor"},
		{"quote in club", "club:v", "a\"b", "", "invalid club"},
		{"bidi in anchor", "club:v", "", "x‮y", "invalid anchor"},
		{"angle bracket", "anchor:<gno-form>", "", "", "invalid family"},
	}
	for _, tc := range cases {
		uassert.AbortsContains(t, cur, tc.msg, func() {
			Append(cross(cur), tc.family, tc.club, tc.anchor, 0, "body")
		}, tc.name)
	}
	uassert.AbortsContains(t, cur, "body is required", func() {
		Append(cross(cur), "club:v", "", "", 0, "  ​  ")
	})
	uassert.AbortsContains(t, cur, "body is too long", func() {
		Append(cross(cur), "club:v", "", "", 0, strings.Repeat("x", MaxBodyLen+1))
	})
	uassert.AbortsContains(t, cur, "post not found", func() {
		Append(cross(cur), "club:v", "", "", 999999, "reply to nothing")
	})
	uassert.AbortsContains(t, cur, "invalid meta", func() {
		AppendMeta(cross(cur), "club:v", "", "", 0, "body", "line\nbreak")
	})

	// The longest anchor still fits in a family.
	long := strings.Repeat("a", MaxAnchorLen)
	id := Append(cross(cur), "anchor:"+long, "", long, 0, "Long anchor works")
	p, _ := Get(id)
	uassert.Equal(t, long, p.Anchor)

	// Bodies are cleaned of bidi and zero-width characters and CRLF.
	id = Append(cross(cur), "club:v", "", "", 0, "a‮b\r\nc")
	p, _ = Get(id)
	uassert.Equal(t, "ab\nc", p.Body)
}

func TestRetract(cur realm, t *testing.T) {
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Append(cross(cur), "club:retract", "", "", 0, "Something I regret")

	testing.SetRealm(testing.NewUserRealm(bob))
	uassert.AbortsContains(t, cur, "only the author", func() {
		Retract(cross(cur), id)
	})

	testing.SetRealm(testing.NewUserRealm(alice))
	Retract(cross(cur), id)
	p, _ := Get(id)
	uassert.True(t, p.Retracted)
	uassert.Equal(t, "Something I regret", p.Body, "retracting never deletes")
}

func TestRateLimit(cur realm, t *testing.T) {
	spammer := testutils.TestAddress("spammer")
	testing.SetRealm(testing.NewUserRealm(spammer))
	for i := 0; i < RateMax; i++ {
		Append(cross(cur), "club:rate", "", "", 0, "post")
	}
	uassert.AbortsContains(t, cur, "rate limit", func() {
		Append(cross(cur), "club:rate", "", "", 0, "one too many")
	})

	testing.SkipHeights(RateWindow)
	testing.SetRealm(testing.NewUserRealm(spammer))
	Append(cross(cur), "club:rate", "", "", 0, "allowed again")
}

func TestActiveFamiliesPaging(cur realm, t *testing.T) {
	testing.SkipHeights(RateWindow)
	for i := 0; i < 5; i++ {
		testing.SkipHeights(1)
		testing.SetRealm(testing.NewUserRealm(alice))
		Append(cross(cur), "club:page"+strconv.Itoa(i), "", "", 0, "post")
	}
	first, cursor := ActiveFamiliesAfter("", 2)
	uassert.Equal(t, 2, len(first))
	uassert.Equal(t, "club:page4", first[0], "newest first")
	second, _ := ActiveFamiliesAfter(cursor, 2)
	uassert.Equal(t, "club:page2", second[0])
}

func TestRender(cur realm, t *testing.T) {
	testing.SkipHeights(RateWindow)
	testing.SetRealm(testing.NewUserRealm(alice))
	id := Append(cross(cur), "club:render", "render", "", 0, "# Not a heading\n\n<gno-form exec=\"Retract\"></gno-form>")

	home := Render("")
	uassert.True(t, strings.Contains(home, "Fork Club commons"), home)

	compose := Render("compose?family=club%3Arender&club=render&parent=" + itoa(id) + "&back=%2Fr%2Fdemo%2Fclub%3Arender")
	uassert.True(t, strings.Contains(compose, `<gno-form exec="Append"`), compose)
	uassert.True(t, strings.Contains(compose, "[← Back](/r/demo/club:render)"), compose)

	bad := Render("compose?family=club%3Ax%0A%0A%3Cgno-form%3E")
	uassert.True(t, strings.Contains(bad, "invalid family"), bad)
	uassert.False(t, strings.Contains(bad, "<gno-form"), bad)

	post := Render("p/" + itoa(id))
	uassert.True(t, strings.Contains(post, "Post #"+itoa(id)), post)
	uassert.True(t, strings.Contains(post, `\<gno-form`), "user bodies must not inject forms: "+post)
	uassert.True(t, strings.Contains(post, "(/r/forkclub/commons/v1:compose?family=club%3Arender&club=render&parent="+itoa(id)+")"), post)
	uassert.True(t, strings.Contains(post, "(/r/forkclub/commons/v1$help&func=Retract&id="+itoa(id)+")"), post)

	evil := Render("compose?family=club%3Arender&back=%2Fx)%5Bpwn%5D(https%3A%2F%2Fevil")
	uassert.False(t, strings.Contains(evil, "evil"), "unsafe back links are dropped: "+evil)

	uassert.Equal(t, "/r/forkclub/commons/v1", URL())
	uassert.True(t, strings.HasPrefix(ComposeURL("club:x", "x", "", 0, ""), "/r/forkclub/commons/v1:compose?family=club%3Ax"))
}

func TestExcerptIsBoundedAndRuneSafe(t *testing.T) {
	long := strings.Repeat("é ", 2000)
	e := excerpt(long, 80)
	uassert.True(t, len(e) <= 80+len("…"), e)
	uassert.True(t, strings.HasSuffix(e, "…"))
	for _, r := range e {
		uassert.True(t, r != '�', "excerpt must not split a character")
	}
}

func TestListsAcrossChunks(cur realm, t *testing.T) {
	poster := testutils.TestAddress("chunky")
	first := uint64(0)
	last := uint64(0)
	for i := 0; i < 70; i++ {
		if i%RateMax == 0 {
			testing.SkipHeights(RateWindow)
		}
		testing.SetRealm(testing.NewUserRealm(poster))
		last = Append(cross(cur), "club:chunks", "", "", 0, "post")
		if first == 0 {
			first = last
		}
	}
	all := FamilyThreads("club:chunks", 0, 100)
	uassert.Equal(t, 70, len(all))
	uassert.Equal(t, last, all[0].ID, "newest first")
	uassert.Equal(t, first, all[69].ID)

	page := FamilyThreads("club:chunks", last-4, 10)
	uassert.Equal(t, 10, len(page))
	uassert.Equal(t, last-5, page[0].ID, "before is exclusive")
	uassert.Equal(t, 70, len(AuthorPosts(poster, 0, 100)))
}
