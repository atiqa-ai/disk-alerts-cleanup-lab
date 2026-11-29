job "disk-lab-guard-e2e" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${node.unique.name}"
    value     = "ubuntu-2"
  }

  group "guard" {
    count = 1
    task "sleep" {
      driver = "docker"
      config {
        image      = "alpine:3.20"
        command    = "sleep"
        args       = ["1200"]
        force_pull = false
      }
      resources {
        cpu    = 50
        memory = 64
      }
    }
  }
}
