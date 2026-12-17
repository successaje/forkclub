package nolinks

import (
	"testing"

	"gno.land/p/forkclub/policy/v0"
)

func TestVisible(t *testing.T) {
	c := policy.Context{Club: "test", Height: 100}
	cases := []struct {
		name string
		post policy.Post
		want policy.Visibility
	}{
		{"plain text", policy.Post{Body: "hello"}, policy.Show},
		{"link from unnamed author", policy.Post{Body: "see https://example.com"}, policy.Collapse},
		{"markdown link from unnamed author", policy.Post{Body: "[x](/r/foo)"}, policy.Collapse},
		{"link from named author", policy.Post{AuthorName: "alice", Body: "see https://gno.land"}, policy.Show},
	}
	for _, tc := range cases {
		if got := Visible(tc.post, c); got != tc.want {
			t.Errorf("%s: got %s, want %s", tc.name, got.String(), tc.want.String())
		}
	}

	spam := policy.Context{Labels: []policy.Label{{Kind: policy.LabelSpam}}}
	if Visible(policy.Post{AuthorName: "alice", Body: "hi"}, spam) != policy.Hide {
		t.Errorf("moderator labels must still apply")
	}
}
