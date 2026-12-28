package sopflow

import "testing"

func TestSanitizeTripCodeSegment(t *testing.T) {
	cases := []struct {
		in   string
		want string
	}{
		{"bkg-20261229-001", "BKG-20261229-001"},
		{"../../etc/passwd", "ETCPASSWD"},
		{"ASGN_2026 12/01", "ASGN_20261201"},
		{"---___---", ""},
		{"   ", ""},
		{"ABCDEFGHIJ1234567890ABCDEFGHIJ1234567890ABCDEFGHIJ1234567890", "ABCDEFGHIJ1234567890ABCDEFGHIJ1234567890ABCDEFGH"},
	}

	for _, tc := range cases {
		got := sanitizeTripCodeSegment(tc.in)
		if got != tc.want {
			t.Fatalf("sanitizeTripCodeSegment(%q) = %q, want %q", tc.in, got, tc.want)
		}
	}
}

func TestSanitizeMediaPrefix(t *testing.T) {
	cases := []struct {
		in   string
		want string
	}{
		{"fuel", "FUEL"},
		{"tire_repair", "TIRE_REPAIR"},
		{"e-toll/bbm", "E-TOLLBBM"},
		{"", ""},
	}

	for _, tc := range cases {
		got := sanitizeMediaPrefix(tc.in)
		if got != tc.want {
			t.Fatalf("sanitizeMediaPrefix(%q) = %q, want %q", tc.in, got, tc.want)
		}
	}
}
