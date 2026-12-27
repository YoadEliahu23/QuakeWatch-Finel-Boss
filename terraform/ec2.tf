resource "aws_instance" "k3s" {
  depends_on = [
    aws_iam_role_policy.quakewatch_parameters,
    aws_iam_role_policy_attachment.monitoring_ssm
  ]
  ami                  = data.aws_ami.ubuntu.id
  instance_type        = "c7i-flex.large"
  subnet_id            = module.vpc.public_subnets[0]
  iam_instance_profile = aws_iam_instance_profile.quakewatch_monitoring.name

  vpc_security_group_ids      = [aws_security_group.this.id]
  associate_public_ip_address = true

  user_data = file("install-k3s.sh")

  root_block_device {
    volume_size = 20
  }

  tags = {
    Name = "quakewatch-k3s"
  }

  key_name = aws_key_pair.k3s.key_name

}

resource "aws_key_pair" "k3s" {
  key_name   = "quakewatch-k3s-key"
  public_key = file(pathexpand("~/.ssh/id_ed25519.pub"))
}

# NODE 2

resource "aws_instance" "monitoring" {
  depends_on = [
    aws_iam_role_policy.quakewatch_parameters,
    aws_iam_role_policy_attachment.monitoring_ssm
  ]
  ami           = data.aws_ami.ubuntu.id
  instance_type = "c7i-flex.large"
  subnet_id     = module.vpc.public_subnets[1]

  iam_instance_profile = aws_iam_instance_profile.quakewatch_monitoring.name

  vpc_security_group_ids      = [aws_security_group.monitoring.id]
  associate_public_ip_address = true

  user_data = templatefile("install-k3s-agent.sh.tftpl", {
    server_ip = aws_instance.k3s.private_ip
    server_id = aws_instance.k3s.id
  })

  root_block_device {
    volume_size = 20
  }

  tags = {
    Name = "quakewatch-monitoring"
  }

  key_name = aws_key_pair.k3s.key_name
}
