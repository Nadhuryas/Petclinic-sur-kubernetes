# Vagrantfile - Single VM Kubernetes pour Spring PetClinic
Vagrant.configure("2") do |config|
  # Configuration de base
  config.vm.box = "ubuntu/focal64"
  config.vm.hostname = "petclinic-k8s"
  
  # Réseau - accessible depuis votre machine
  config.vm.network "private_network", ip: "192.168.56.100"
  
  # Partager le dossier courant avec les fichiers du projet
  config.vm.synced_folder ".", "/home/vagrant/project"
  
  # Configuration des ressources (comme spécifié)
  config.vm.provider "virtualbox" do |vb|
    vb.name = "petclinic-single-vm"
    vb.memory = "4096"    # 4GB RAM
    vb.cpus = "2"         # 2 cœurs CPU
    vb.customize ["modifyvm", :id, "--ioapic", "on"]
  end
  