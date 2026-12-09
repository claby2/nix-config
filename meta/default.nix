_: {
  tailnetName = "tail983a17.ts.net";
  # Stable tailnet IPv4 addresses (`tailscale ip -4 <host>`).
  tailscaleIPs = {
    cherrim = "100.111.150.115";
    altaria = "100.71.84.105";
  };
  # TLD for homelab-internal DNS.
  # Tailscale split DNS in the admin console routes this TLD to the dns server
  # host's tailnet IP — update it there too if this ever changes.
  internalTld = "internal";
  ca = {
    root = ./ca/root_ca.crt;
    intermediate = ./ca/intermediate_ca.crt;
  };
  sshPublicKeys = {
    altaria = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIg8SRUjPyiBA/aucB/p5ZroCQ+peJsdCeQF46LX5S2u";
    applin = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMIgpfqrD63csQegPzBTBPcNJbzgdsBkJhDm/w1uchE+";
    cherrim = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKWnEbFFp+O3Y+6kmudC9DnmWylgkABxLk2gbXFAT+vK";
    browncs = # Key on Brown CS machine
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGF7r6WW7gCyUSPbPHFTOrqWZyCTd+h+DFkkKgs6jeWa";
  };
}
