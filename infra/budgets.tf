# Free AWS Budgets cost guardrail (monitoring-only budgets without actions are unlimited and free).
# Alerts at 50% actual, 100% actual, and 100% forecasted monthly spend.
resource "aws_budgets_budget" "monthly_cost" {
  count = var.budget_alert_email != "" ? 1 : 0

  name         = "${var.project_name}-monthly-cost-guardrail"
  budget_type  = "COST"
  limit_amount = var.budget_limit_usd
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_types {
    include_credit             = false
    include_discount           = true
    include_other_subscription = true
    include_recurring          = true
    include_refund             = false
    include_subscription       = true
    include_support            = true
    include_tax                = true
    include_upfront            = true
    use_amortized              = false
    use_blended                = false
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_alert_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_alert_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_alert_email]
  }
}

# Free AWS Cost Anomaly Detection monitor & daily email alert ($0/month).
# Closes the $1-$99 blind spot left by AWS's default $100 anomaly threshold.
resource "aws_ce_anomaly_monitor" "services" {
  count    = var.budget_alert_email != "" ? 1 : 0
  provider = aws.us_east_1

  name              = "Default-Services-Monitor"
  monitor_type      = "DIMENSIONAL"
  monitor_dimension = "SERVICE"
}

resource "aws_ce_anomaly_subscription" "daily" {
  count    = var.budget_alert_email != "" ? 1 : 0
  provider = aws.us_east_1

  name      = "Default-Services-Subscription"
  frequency = "DAILY"

  monitor_arn_list = [aws_ce_anomaly_monitor.services[0].arn]

  subscriber {
    type    = "EMAIL"
    address = var.budget_alert_email
  }

  threshold_expression {
    dimension {
      key           = "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
      match_options = ["GREATER_THAN_OR_EQUAL"]
      values        = [var.anomaly_threshold_usd]
    }
  }
}

# Activate user-defined Cost Allocation Tags ($0/month) so AWS Billing UI
# can attribute spend by Project/ManagedBy/Repo/Component.
resource "aws_ce_cost_allocation_tag" "portfolio" {
  for_each = toset(["Project", "ManagedBy", "Repo", "Component"])
  provider = aws.us_east_1

  tag_key = each.value
  status  = "Active"
}
