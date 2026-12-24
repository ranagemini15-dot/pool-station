import * as React from "react";
import { cva, type VariantProps } from "class-variance-authority";
import { cn } from "@/lib/utils";

const buttonVariants = cva(
  "inline-flex items-center justify-center gap-1.5 whitespace-nowrap rounded-lg text-sm font-medium transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-1 disabled:pointer-events-none disabled:opacity-50",
  {
    variants: {
      variant: {
        default:
          "bg-primary text-primary-foreground font-semibold hover:bg-brand-primary-hover",
        accent:
          "bg-primary text-primary-foreground font-semibold hover:bg-brand-primary-hover",
        destructive:
          "bg-destructive text-destructive-foreground font-semibold hover:bg-destructive/90",
        decline:
          "border border-brand-decline bg-card text-brand-decline font-semibold hover:bg-brand-decline-soft",
        "outline-teal":
          "border border-primary bg-card text-primary font-semibold hover:bg-accent",
        outline:
          "border border-border bg-card text-foreground hover:border-primary/50 hover:bg-accent/50 hover:text-primary",
        secondary:
          "bg-secondary text-secondary-foreground hover:bg-accent hover:text-primary",
        ghost:
          "text-muted-foreground hover:bg-secondary hover:text-foreground",
        link: "text-primary font-semibold underline-offset-4 hover:underline",
      },
      size: {
        default: "h-9 px-3.5 py-2",
        sm: "h-8 rounded-lg px-3 text-xs",
        lg: "h-10 rounded-lg px-5",
        icon: "h-8 w-8 rounded-lg",
      },
    },
    defaultVariants: {
      variant: "default",
      size: "default",
    },
  }
);

export interface ButtonProps
  extends React.ButtonHTMLAttributes<HTMLButtonElement>,
    VariantProps<typeof buttonVariants> {}

export const Button = React.forwardRef<HTMLButtonElement, ButtonProps>(
  ({ className, variant, size, ...props }, ref) => (
    <button
      ref={ref}
      className={cn(buttonVariants({ variant, size, className }))}
      {...props}
    />
  )
);
Button.displayName = "Button";

export { buttonVariants };
