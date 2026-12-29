package rbac

import "testing"

func TestSelectBuiltInPrimaryRole(t *testing.T) {
	tests := []struct {
		name   string
		scopes []UserScope
		want   string
	}{
		{
			name:   "no active scopes falls back to USER",
			scopes: []UserScope{{RoleCode: "DRIVER", IsActive: false}},
			want:   "USER",
		},
		{
			name: "driver changed to security",
			scopes: []UserScope{
				{RoleCode: "SECURITY", IsActive: true},
				{RoleCode: "DRIVER", IsActive: false},
			},
			want: "SECURITY",
		},
		{
			name: "multi-role picks highest precedence built-in role",
			scopes: []UserScope{
				{RoleCode: "DRIVER", IsActive: true},
				{RoleCode: "APPROVER", IsActive: true},
				{RoleCode: "SECURITY", IsActive: true},
			},
			want: "APPROVER",
		},
		{
			name: "custom role ignored for built-in enum primary role",
			scopes: []UserScope{
				{RoleCode: "DISPATCHER_CUSTOM", IsActive: true},
			},
			want: "USER",
		},
		{
			name: "custom role alongside built-in role keeps built-in role",
			scopes: []UserScope{
				{RoleCode: "DISPATCHER_CUSTOM", IsActive: true},
				{RoleCode: "SECURITY", IsActive: true},
			},
			want: "SECURITY",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			if got := selectBuiltInPrimaryRole(tc.scopes); got != tc.want {
				t.Fatalf("selectBuiltInPrimaryRole() = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestHasActiveDriverScope(t *testing.T) {
	if hasActiveDriverScope([]UserScope{{RoleCode: "SECURITY", IsActive: true}}) {
		t.Fatal("expected false when only SECURITY scope is active")
	}
	if hasActiveDriverScope([]UserScope{{RoleCode: "DRIVER", IsActive: false}}) {
		t.Fatal("expected false when DRIVER scope is inactive")
	}
	if !hasActiveDriverScope([]UserScope{{RoleCode: "driver", IsActive: true}}) {
		t.Fatal("expected true when DRIVER scope is active")
	}
}
