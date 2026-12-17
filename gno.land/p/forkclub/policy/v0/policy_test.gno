package policy

import "testing"

const (
	alice address = "g1ld4uhnj0ex5jqgxacqy4lxk7yqm3ukdl8kk0tw"
	bob   address = "g1j39fhg29uehm7twwnhvnpz3ggrm6tprhq65t0t"
)

func post() Post {
	return Post{ID: 1, Author: alice, AuthorFirstHeight: 10, Body: "hello", Height: 20}
}

func ctx(labels ...string) Context {
	c := Context{Club: "test", Height: 1000}
	for _, k := range labels {
		c.Labels = append(c.Labels, Label{Kind: k, By: bob, Height: 30})
	}
	return c
}

func expect(t *testing.T, name string, got, want Visibility) {
	t.Helper()
	if got != want {
		t.Errorf("%s: got %s, want %s", name, got.String(), want.String())
	}
}

func TestOpen(t *testing.T) {
	expect(t, "no labels", Open(post(), ctx()), Show)
	expect(t, "hide label", Open(post(), ctx(LabelHide)), Hide)
	expect(t, "spam label", Open(post(), ctx(LabelSpam)), Hide)
	expect(t, "off-topic label", Open(post(), ctx(LabelOffTopic)), Collapse)
	expect(t, "sensitive label", Open(post(), ctx(LabelSensitive)), Collapse)
	expect(t, "pin label", Open(post(), ctx(LabelPin)), Show)

	p := post()
	p.Retracted = true
	expect(t, "retracted", Open(p, ctx()), Collapse)
}

func TestNamed(t *testing.T) {
	expect(t, "no name", Named(post(), ctx()), Hide)
	p := post()
	p.AuthorName = "alice"
	expect(t, "named", Named(p, ctx()), Show)
	expect(t, "named but spam", Named(p, ctx(LabelSpam)), Hide)
}

func TestMinAge(t *testing.T) {
	c := ctx()
	c.Params = map[string]string{"blocks": "500"}
	expect(t, "old enough", MinAge(post(), c), Show)

	p := post()
	p.AuthorFirstHeight = 900
	expect(t, "too young", MinAge(p, c), Hide)

	p.AuthorFirstHeight = 0
	expect(t, "unknown first post", MinAge(p, c), Hide)

	c.Params["blocks"] = "not-a-number"
	expect(t, "invalid param falls back to default", MinAge(post(), c), Hide)
}

func TestAllowlist(t *testing.T) {
	c := ctx()
	c.Params = map[string]string{"addrs": bob.String() + ", " + alice.String()}
	expect(t, "listed", Allowlist(post(), c), Show)

	c.Params["addrs"] = bob.String()
	expect(t, "not listed", Allowlist(post(), c), Hide)
	expect(t, "empty list", Allowlist(post(), ctx()), Hide)
}

func TestNoRetracted(t *testing.T) {
	p := post()
	expect(t, "live post", NoRetracted(p, ctx()), Show)
	p.Retracted = true
	expect(t, "retracted", NoRetracted(p, ctx()), Hide)
}

func TestBuiltins(t *testing.T) {
	seen := map[string]bool{}
	for _, b := range Builtins() {
		if b.Fn == nil || b.Name == "" || b.Description == "" {
			t.Errorf("incomplete builtin %q", b.Name)
		}
		if seen[b.Name] {
			t.Errorf("duplicate builtin %q", b.Name)
		}
		seen[b.Name] = true
	}
	if Builtins()[0].Name != "open" {
		t.Errorf("open must be the first (default) policy")
	}
}

func TestLabelKinds(t *testing.T) {
	if !IsLabelKind(LabelPin) || IsLabelKind("delete") {
		t.Errorf("IsLabelKind is wrong")
	}
	kinds := LabelKinds()
	kinds[0] = "mutated"
	if LabelKinds()[0] != LabelHide {
		t.Errorf("LabelKinds must return a copy")
	}
}
