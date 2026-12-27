# NODE 2

resource "aws_iam_role" "monitoring_ssm" {
  name = "quakewatch-monitoring-ssm-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "monitoring_ssm" {
  role       = aws_iam_role.monitoring_ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "quakewatch_monitoring" {
  role = aws_iam_role.monitoring_ssm.name
}

data "aws_caller_identity" "current" {}


resource "aws_iam_role_policy" "quakewatch_parameters" {
  name = "quakewatch-parameters"
  role = aws_iam_role.monitoring_ssm.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ssm:GetParameter"
        ]
        Resource = [
          "arn:aws:ssm:eu-central-1:${data.aws_caller_identity.current.account_id}:parameter/quakewatch/database/password",
          "arn:aws:ssm:eu-central-1:${data.aws_caller_identity.current.account_id}:parameter/quakewatch/database/postgres-password",
          "arn:aws:ssm:eu-central-1:${data.aws_caller_identity.current.account_id}:parameter/quakewatch/application/hash-pepper"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "ssm:GetParameter",
          "ssm:PutParameter"
        ]
        Resource = "arn:aws:ssm:eu-central-1:${data.aws_caller_identity.current.account_id}:parameter/quakewatch/k3s/token/*"
      }
    ]
  })
}
