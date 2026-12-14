# ADR 0002: Fluent Bit and CloudWatch

Fluent Bit runs as a DaemonSet, parses container JSON/CRI logs, preserves `request_id`, and sends logs to `/aws/k3s/dv-akim-shakirov-0873`. CloudWatch retention is 30 days. The node instance profile supplies AWS credentials.
