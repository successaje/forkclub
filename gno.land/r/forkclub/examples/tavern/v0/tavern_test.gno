package tavern

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"

	"gno.land/r/forkclub/commons/v1"
	forkclub "gno.land/r/forkclub/v1"
)

func TestEmbeddedDiscussion(cur realm, t *testing.T) {
	uassert.Equal(t, "gno.land/r/forkclub/examples/tavern/v0", Anchor())
	page := Render("")
	uassert.True(t, strings.Contains(page, "No threads yet."), page)

	testing.SetRealm(testing.NewUserRealm(testutils.TestAddress("patron")))
	commons.Append(cross(cur), forkclub.AnchorPrefix+Anchor(), "", Anchor(), 0, "Who keeps the ale this cold?")

	page = Render("")
	uassert.True(t, strings.Contains(page, "<gno-foreign"), page)
	uassert.True(t, strings.Contains(page, "Who keeps the ale this cold?"), page)
	uassert.True(t, strings.Contains(page, "1 thread ·"), page)
}
