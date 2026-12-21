################ NETWORK STUFF ####################
resource "null_resource" "network_setup_prod" {
  triggers = {
    always_run = timestamp()
  }

  provisioner "local-exec" {
    environment = {
      DOCKER_NETWORK_NAME = var.docker_network_name
    }
    command = <<EOT
      if docker network inspect -- "$DOCKER_NETWORK_NAME" >/dev/null 2>&1; then
        echo "Network exists. Deleting..."
        docker network rm -- "$DOCKER_NETWORK_NAME"
      fi
      docker network create --driver bridge -- "$DOCKER_NETWORK_NAME"
    EOT
  }
}


################## CONFIG #######################
locals {
  enriched_template_vars = merge(
    var.shared_template_vars,
    {
      docker_project_network = var.docker_network_name
    }
  )
}

resource "null_resource" "always_run" {
  triggers = {
    always_run = timestamp()
  }
}

data "template_file" "global_config_investing_allocation_optimizer_prod" {
  template = file(var.config_template_path)
  vars     = local.enriched_template_vars
}

resource "local_file" "global_config_file_investing_allocation_optimizer_prod" {
  content    = data.template_file.global_config_investing_allocation_optimizer_prod.rendered
  filename   = var.config_path
  depends_on = [null_resource.always_run]
}

