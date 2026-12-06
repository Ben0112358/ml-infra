# ml-infra

`ml-infra` is the **infrastructure layer** of the ML homelab system.  
It ensures that every run has the same **filesystem layout, configs, logs, and network setup** that the rest of the pipeline depends on.

You normally **don’t run this repo directly** (although you can). It is automatically executed in **pipeline mode** through [`ml-pipeline`](https://github.com/Ben0112358/ml-pipeline).

---

## What It Sets Up

- **Root folder** → `$ML_HOMELAB_ROOT`
- **Subfolders**:
  - `data/raw` → raw datasets  
  - `data/clean` → processed datasets  
  - `models/` → trained model artifacts  
  - `configs/` → generated YAML configs  
  - `logs/infra` → infra logs  
  - `logs/data` → data preprocessing logs  
  - `logs/training` → training logs  
  - `logs/serving` → serving logs  
  - `logs/ui` → UI logs  
  - `logs/pipeline` → pipeline logs  

- **Generated config file** for each run → `${ML_HOMELAB_ROOT}/configs/config_<project>_<mode>_<timestamp>.yaml`  
- **Project- and mode-specific infra** via Terraform modules. Docker networks are handled here for example.

---

## Usage
You don’t interact with `ml-infra` directly.  
Instead, it runs automatically when you launch the pipeline from [`ml-pipeline`](https://github.com/Ben0112358/ml-pipeline):

```bash
bash execute.sh <project_name> <mode>
```

### Running It Directly
To run `ml-infra` on its own, for example while developing a project module, you need:

- **Terraform** (CI uses version 1.12.2)
- **Docker CLI**, because every project module creates the project's Docker network with `docker network` commands
- A shell with `mkdir` and `chmod`, which create the folders

Set the five inputs (see [Inputs](#inputs)) and apply from the repo root:

```bash
export TF_VAR_ml_homelab_root=/path/to/ml_homelab
export TF_VAR_mode=dev
export TF_VAR_project_name=dummy_project
export TF_VAR_docker_network_name=dummy_project_network
export TF_VAR_timestamp=$(date +%Y%m%d_%H%M%S)

terraform init
terraform apply
```

If a Docker network with the given name already exists, the project module deletes it and creates it again.

Pull requests to `main` run `terraform fmt -check -recursive` and `terraform validate` in CI, so run both locally before opening one.

---

### As a Developer
The repo is organized like this:

```
├── main.tf              # shared infra setup
├── outputs.tf           # defines exported outputs (env vars)
├── variables.tf         # input variables
├── globals.tf           # shared local values (folder paths used by main.tf)
├── modules/
│   ├── dev/
│   │   └── <project>/
│   │       ├── main.tf
│   │       └── variables.tf
│   └── prod/
│       └── <project>/
│           ├── main.tf
│           └── variables.tf
└── templates/
    └── config.yaml.tmpl # template for generated configs
```

- Every **project must exist in both `dev/` and `prod/`** under `modules/`. The implementation of `dummy_project` can be used as inspiration for your own projects. 
- `main.tf` wires up the shared infra and invokes the appropriate project+mode module.  
- `templates/config.yaml.tmpl` defines the config file structure that will be generated for each run.  
- `outputs.tf` outputs of the run.

#### Adding a Project
To add a new project, for example `my_project`:

1. Create `modules/dev/my_project/` and `modules/prod/my_project/`, each with a `main.tf` and a `variables.tf`. Copying `modules/dev/dummy_project/` and `modules/prod/dummy_project/` is the easiest start.
2. Make sure each `variables.tf` declares the four inputs that `main.tf` passes to every project module: `shared_template_vars`, `config_template_path`, `config_path`, and `docker_network_name`.
3. In `main.tf`, add two module blocks, `my_project_dev` and `my_project_prod`, modelled on `dummy_project_dev` and `dummy_project_prod`. Point `source` at the new folders and set `count` so each block only runs for its own mode and `var.project_name == "my_project"`.
4. Run with `TF_VAR_project_name=my_project`. Without the module blocks in `main.tf`, the new folders are never used.

#### Inputs
The root module reads five input variables, each set through an environment variable (see `variables.tf`):

- `TF_VAR_ml_homelab_root` → root folder under which all folders and configs are created
- `TF_VAR_mode` → `dev` or `prod` (lowercase), selects the module under `modules/dev/` or `modules/prod/`
- `TF_VAR_project_name` → project to run infra for
- `TF_VAR_docker_network_name` → name of the project's Docker network
- `TF_VAR_timestamp` → timestamp of the execution, used in the generated config file name

A project module only runs when `mode` and `project_name` match one of the project modules wired up in `main.tf`. Otherwise only the shared folders are created, and no config file or Docker network is set up.

---

## Terraform Outputs
A special feature of `outputs.tf` is that if you define an **UPPER CASE output**, it will become an environment variable which can be used by stages further down the ml pipeline. This is the case with `CONFIG_PATH` for example, which is used by stages down the pipeline in config.py so that we can conveniently import all relevant paths in python.

---

## Role in the Ecosystem

- **First stage** of any pipeline execution.  
- Guarantees a **consistent directory structure** for data, models, logs, and configs. 
- Generates configs and env vars that later stages (`ml-data`, `ml-training`, `ml-serving`, etc.) rely on.  
---
