import type { Config } from "tailwindcss";
import tailwindcssAnimate from "tailwindcss-animate";

const config: Config = {
  darkMode: ["class"],
  content: [
    "./src/pages/**/*.{ts,tsx}",
    "./src/components/**/*.{ts,tsx}",
    "./src/app/**/*.{ts,tsx}",
    "./src/theme/**/*.{ts,tsx}",
  ],
  theme: {
    container: {
      center: true,
      padding: "1.5rem",
      screens: {
        "2xl": "1440px",
      },
    },
    extend: {
      fontFamily: {
        heading: [
          "var(--font-jakarta)",
          "Plus Jakarta Sans",
          "Inter",
          "ui-sans-serif",
          "system-ui",
          "sans-serif",
        ],
        sans: [
          "var(--font-inter)",
          "Inter",
          "Plus Jakarta Sans",
          "ui-sans-serif",
          "system-ui",
          "-apple-system",
          "BlinkMacSystemFont",
          "Segoe UI",
          "Roboto",
          "sans-serif",
        ],
      },
      colors: {
        border: "hsl(var(--border))",
        input: "hsl(var(--input))",
        ring: "hsl(var(--ring))",
        background: "hsl(var(--background))",
        foreground: "hsl(var(--foreground))",
        primary: {
          DEFAULT: "hsl(var(--primary))",
          foreground: "hsl(var(--primary-foreground))",
        },
        brand: {
          primary: "hsl(var(--primary))",
          "primary-hover": "hsl(var(--brand-primary-hover))",
          tint: "hsl(var(--brand-tint))",
          "tint-foreground": "hsl(var(--primary))",
          decline: "hsl(var(--action-decline))",
          "decline-soft": "hsl(var(--action-decline-soft))",
          accent: "hsl(var(--brand-accent))",
          "accent-foreground": "hsl(var(--brand-accent-foreground))",
        },
        tooltip: {
          dark: "hsl(var(--tooltip-dark))",
        },
        secondary: {
          DEFAULT: "hsl(var(--secondary))",
          foreground: "hsl(var(--secondary-foreground))",
        },
        destructive: {
          DEFAULT: "hsl(var(--destructive))",
          foreground: "hsl(var(--destructive-foreground))",
        },
        muted: {
          DEFAULT: "hsl(var(--muted))",
          foreground: "hsl(var(--muted-foreground))",
          subtle: "hsl(var(--text-subtle))",
        },
        accent: {
          DEFAULT: "hsl(var(--accent))",
          foreground: "hsl(var(--accent-foreground))",
        },
        popover: {
          DEFAULT: "hsl(var(--popover))",
          foreground: "hsl(var(--popover-foreground))",
        },
        card: {
          DEFAULT: "hsl(var(--card))",
          foreground: "hsl(var(--card-foreground))",
        },
        status: {
          available: {
            DEFAULT: "hsl(var(--status-available))",
            soft: "hsl(var(--status-available-soft))",
          },
          "due-soon": {
            DEFAULT: "hsl(var(--status-due-soon))",
            soft: "hsl(var(--status-due-soon-soft))",
          },
          booked: {
            DEFAULT: "hsl(var(--status-booked))",
            soft: "hsl(var(--status-booked-soft))",
          },
          maintenance: {
            DEFAULT: "hsl(var(--status-maintenance))",
            soft: "hsl(var(--status-maintenance-soft))",
          },
          overdue: {
            DEFAULT: "hsl(var(--status-overdue))",
            soft: "hsl(var(--status-overdue-soft))",
          },
          "out-of-service": {
            DEFAULT: "hsl(var(--status-out-of-service))",
            soft: "hsl(var(--status-out-of-service-soft))",
          },
        },
      },
      borderRadius: {
        xl: "0.75rem",
        lg: "var(--radius)",
        md: "calc(var(--radius) - 2px)",
        sm: "calc(var(--radius) - 4px)",
      },
      boxShadow: {
        "row-hover": "0 4px 16px rgba(14, 124, 134, 0.08)",
        "card-overlap": "0 8px 24px rgba(15, 23, 42, 0.07)",
        "rail-btn": "0 1px 3px rgba(15, 23, 42, 0.06)",
      },
    },
  },
  plugins: [tailwindcssAnimate],
};

export default config;
