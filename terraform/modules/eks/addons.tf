# Define Kubernetes managed add-ons
locals {
  cluster_addons = {
    # Provide native AWS VPC networking
    vpc-cni = {
      before_compute = true
      most_recent    = true
    }

    # Provide internal Kubernetes DNS
    coredns = {
      most_recent = true
    }

    # Manage Kubernetes Service networking
    kube-proxy = {
      most_recent = true
    }

    # Enable workload IAM credentials
    eks-pod-identity-agent = {
      before_compute = true
      most_recent    = true
    }

    # Enable persistent EBS storage
    aws-ebs-csi-driver = {
      most_recent = true

      pod_identity_association = [
        {
          role_arn        = var.ebs_csi_role_arn
          service_account = "ebs-csi-controller-sa"
        }
      ]
    }
  }
}
