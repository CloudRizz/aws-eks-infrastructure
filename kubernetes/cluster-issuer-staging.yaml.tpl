# Configure Let's Encrypt staging certificate issuance
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-staging
spec:
  acme:
    # Use the staging ACME endpoint
    server: https://acme-staging-v02.api.letsencrypt.org/directory

    # Store the ACME account private key
    privateKeySecretRef:
      name: letsencrypt-staging-account-key

    # Validate domain ownership using Route 53
    solvers:
      - dns01:
          route53:
            hostedZoneID: "${HOSTED_ZONE_ID}"
        selector:
          dnsZones:
            - "${DOMAIN_NAME}"