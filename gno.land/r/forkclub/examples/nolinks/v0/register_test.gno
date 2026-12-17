package nolinks

import (
	"strings"
	"testing"

	"gno.land/p/nt/testutils/v0"
	"gno.land/p/nt/uassert/v0"

	"gno.land/r/forkclub/commons/v1"
	forkclub "gno.land/r/forkclub/v1"
)

func TestRegisterAndUse(cur realm, t *testing.T) {
	mod := testutils.TestAddress("mod")
	testing.SetRealm(testing.NewUserRealm(mod))
	Register(cross(cur))
	uassert.True(t, strings.Contains(forkclub.Render("policies"), "`no-links`"))
	uassert.True(t, strings.Contains(Render(""), "Status: registered."))

	forkclub.NewClub(cross(cur), "linkfree", "Link free", PolicyName)
	stranger := testutils.TestAddress("stranger")
	testing.SetRealm(testing.NewUserRealm(stranger))
	spam := commons.Append(cross(cur), "club:linkfree", "linkfree", "", 0, "cheap tokens at https://example.com")
	plain := commons.Append(cross(cur), "club:linkfree", "linkfree", "", 0, "just saying hi")

	uassert.Equal(t, "collapse", forkclub.Verdict("linkfree", spam))
	uassert.Equal(t, "show", forkclub.Verdict("linkfree", plain))

	uassert.AbortsContains(t, cur, "already registered", func() {
		Register(cross(cur))
	})
}
