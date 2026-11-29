removed {
  from = aws_codestarconnections_connection.github

  lifecycle {
    destroy = false
  }
}

data "aws_codestarconnections_connection" "github" {
  name          = "${var.project_name}-github"
}
