# 🚀 Guide de Déploiement - Spring PetClinic sur Kubernetes

## 📋 Table des Matières
- [Introduction](#introduction)
- [Prérequis](#prérequis)
- [Phase 1 : Configuration de l'Infrastructure](#phase-1--configuration-de-linfrastructure)
- [Phase 2 : Construction de l'Image Docker](#phase-2--construction-de-limage-docker)
- [Phase 3 : Déploiement Kubernetes](#phase-3--déploiement-kubernetes)
- [Phase 4 : Validation et Tests](#phase-4--validation-et-tests)
- [Phase 5 : Monitoring](#phase-5--monitoring)
- [Automatisation avec Scripts](#automatisation-avec-scripts)
- [Dépannage](#dépannage)

---

## Introduction

Ce guide vous accompagne pas à pas dans le déploiement de l'application **Spring PetClinic** sur un cluster Kubernetes haute disponibilité. Nous utilisons Vagrant pour provisionner l'infrastructure, Docker pour la conteneurisation, et Kubernetes pour l'orchestration.

**Temps estimé :** 2-3 heures pour un déploiement complet

**Architecture déployée :**
- 1 nœud master Kubernetes
- 2 nœuds workers
- Application PetClinic (2 réplicas)
- Base de données MySQL avec persistance
- Monitoring avec Metrics Server

---

## Prérequis

### Logiciels Requis

Avant de commencer, vérifiez que vous avez installé :

| Outil | Version | Vérification |
|-------|---------|--------------|
| Vagrant | ≥ 2.3 | `vagrant --version` |
| VirtualBox | ≥ 7.0 | `VBoxManage --version` |
| kubectl | ≥ 1.24 | `kubectl version --client` |
| Docker | ≥ 20.10 | `docker --version` |
| Git | ≥ 2.30 | `git --version` |

### Ressources Système

Votre machine doit disposer de :
- **RAM** : 8 GB minimum (12 GB recommandé)
- **CPU** : 4 cœurs minimum
- **Stockage** : 20 GB d'espace libre

### Cloner ce Repository

```bash
git clone <votre-repo-url>
cd petclinic-k8s
```

---

## Phase 1 : Configuration de l'Infrastructure

### Étape 1.1 : Démarrer le Cluster

Le fichier [`Vagrantfile`](./Vagrantfile) définit notre infrastructure de 3 VMs.

```bash
# Démarrer toutes les machines virtuelles
vagrant up
```

Cette commande va créer et provisionner :
- **k8s-master** (192.168.56.10) - Control Plane
- **k8s-worker1** (192.168.56.11) - Worker Node
- **k8s-worker2** (192.168.56.12) - Worker Node

⏱️ **Durée estimée :** 5-10 minutes

Vérifiez l'état des VMs :

```bash
vagrant status
```

### Étape 1.2 : Initialiser Kubernetes

Connectez-vous au nœud master :

```bash
vagrant ssh k8s-master
```

Initialisez le cluster Kubernetes :

```bash
sudo kubeadm init \
  --apiserver-advertise-address=192.168.56.10 \
  --pod-network-cidr=10.244.0.0/16
```

**📝 Important :** Copiez la commande `kubeadm join` qui s'affiche à la fin. Vous en aurez besoin pour joindre les workers.

### Étape 1.3 : Configurer kubectl

```bash
# Créer le répertoire de configuration
mkdir -p $HOME/.kube

# Copier le fichier admin
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config

# Ajuster les permissions
sudo chown $(id -u):$(id -g) $HOME/.kube/config
```

Vérifiez que kubectl fonctionne :

```bash
kubectl get nodes
```

### Étape 1.4 : Installer le Plugin Réseau

```bash
# Déployer Calico pour la communication inter-pods
kubectl apply -f https://docs.projectcalico.org/manifests/calico.yaml
```

Attendez que Calico soit opérationnel :

```bash
kubectl get pods -n kube-system -w
```

Appuyez sur `Ctrl+C` quand tous les pods sont `Running`.

### Étape 1.5 : Joindre les Workers

**Terminal 2 - Worker1 :**
```bash
vagrant ssh k8s-worker1

# Exécutez la commande kubeadm join que vous avez copiée
sudo kubeadm join 192.168.56.10:6443 --token <VOTRE_TOKEN> \
  --discovery-token-ca-cert-hash sha256:<VOTRE_HASH>
```

**Terminal 3 - Worker2 :**
```bash
vagrant ssh k8s-worker2

# Exécutez la même commande kubeadm join
sudo kubeadm join 192.168.56.10:6443 --token <VOTRE_TOKEN> \
  --discovery-token-ca-cert-hash sha256:<VOTRE_HASH>
```

### Étape 1.6 : Vérifier le Cluster

Retournez sur le master et vérifiez :

```bash
kubectl get nodes
```

✅ **Résultat attendu :**
```
NAME           STATUS   ROLES           AGE   VERSION
k8s-master     Ready    control-plane   10m   v1.28.x
k8s-worker1    Ready    <none>          2m    v1.28.x
k8s-worker2    Ready    <none>          1m    v1.28.x
```

---

## Phase 2 : Construction de l'Image Docker

### Étape 2.1 : Comprendre le Dockerfile

Notre [`Dockerfile`](./docker/dockerfile) utilise une approche **multi-stage** pour :
1. **Stage Build** : Compiler l'application avec Maven
2. **Stage Runtime** : Créer une image légère avec uniquement le JAR

### Étape 2.2 : Builder l'Image

```bash
# Depuis la racine du projet
./scripts/build.sh
```

Ce script exécute automatiquement :
- Le clonage du code source PetClinic
- La construction de l'image Docker
- Le tag de l'image

💡 **Alternative manuelle :**
```bash
docker build -t petclinic:1.0 -f docker/dockerfile .
```

### Étape 2.3 : Tester l'Image Localement

```bash
# Démarrer un conteneur de test
docker run -d -p 8080:8080 --name petclinic-test petclinic:1.0

# Attendre le démarrage (~30 secondes)
sleep 30

# Tester dans le navigateur
# Ouvrez: http://localhost:8080

# Nettoyer
docker stop petclinic-test && docker rm petclinic-test
```

### Étape 2.4 : Pousser l'Image

**Option A : Docker Hub (Recommandé)**

```bash
# Se connecter
docker login

# Taguer et pousser
docker tag petclinic:1.0 <votre-username>/petclinic:1.0
docker push <votre-username>/petclinic:1.0
```

**Option B : Charger sur les Workers**

```bash
# Sauvegarder l'image
docker save petclinic:1.0 > petclinic.tar

# Copier vers les workers
vagrant scp petclinic.tar k8s-worker1:/tmp/
vagrant scp petclinic.tar k8s-worker2:/tmp/

# Charger sur chaque worker
vagrant ssh k8s-worker1 -c "sudo docker load < /tmp/petclinic.tar"
vagrant ssh k8s-worker2 -c "sudo docker load < /tmp/petclinic.tar"
```

---

## Phase 3 : Déploiement Kubernetes

### Architecture des Manifests

```
kubernetes/
├── namespace.yaml              # Isolation logique
├── mysql/
│   ├── mysql-secret.yaml       # Credentials sécurisés
│   ├── mysql-pvc.yaml          # Volume persistant
│   ├── mysql-deployment.yaml   # Déploiement MySQL
│   └── mysql-service.yaml      # Service ClusterIP
├── petclinic/
│   ├── petclinic-configmap.yaml    # Configuration app
│   ├── petclinic-deployment.yaml   # Déploiement app
│   └── petclinic-service.yaml      # Service NodePort
└── ingress/
    └── petclinic-ingress.yaml      # (Optionnel) Ingress
```

### Étape 3.1 : Créer le Namespace

Le fichier [`kubernetes/namespace.yaml`](./kubernetes/namespace.yaml) définit notre namespace dédié.

```bash
kubectl apply -f kubernetes/namespace.yaml
```

Vérifiez :
```bash
kubectl get namespaces
```

### Étape 3.2 : Déployer MySQL

#### 3.2.1 : Créer les Secrets

Le fichier [`kubernetes/mysql/mysql-secret.yaml`](./kubernetes/mysql/mysql-secret.yaml) contient les credentials.

```bash
kubectl apply -f kubernetes/mysql/mysql-secret.yaml
```

#### 3.2.2 : Créer le Volume Persistant

Le fichier [`kubernetes/mysql/mysql-pvc.yaml`](./kubernetes/mysql/mysql-pvc.yaml) réserve 5Gi de stockage.

```bash
kubectl apply -f kubernetes/mysql/mysql-pvc.yaml
```

Vérifiez que le PVC est créé :
```bash
kubectl get pvc -n petclinic
```

#### 3.2.3 : Déployer MySQL

Le fichier [`kubernetes/mysql/mysql-deployment.yaml`](./kubernetes/mysql/mysql-deployment.yaml) configure :
- L'image MySQL 8.0
- Les variables d'environnement depuis le Secret
- Le montage du volume persistant
- Les health checks (liveness & readiness)

```bash
kubectl apply -f kubernetes/mysql/mysql-deployment.yaml
```

#### 3.2.4 : Exposer MySQL

Le fichier [`kubernetes/mysql/mysql-service.yaml`](./kubernetes/mysql/mysql-service.yaml) crée un service ClusterIP.

```bash
kubectl apply -f kubernetes/mysql/mysql-service.yaml
```

#### Vérifier MySQL

```bash
# Surveiller le déploiement
kubectl get pods -n petclinic -w
```

Attendez que le pod MySQL soit en état `Running` (~30-60 secondes).

```bash
# Vérifier les composants MySQL
kubectl get all -n petclinic -l app=mysql
```

### Étape 3.3 : Déployer PetClinic

#### 3.3.1 : Créer la Configuration

Le fichier [`kubernetes/petclinic/petclinic-configmap.yaml`](./kubernetes/petclinic/petclinic-configmap.yaml) contient la configuration Spring Boot.

```bash
kubectl apply -f kubernetes/petclinic/petclinic-configmap.yaml
```

#### 3.3.2 : Déployer l'Application

Le fichier [`kubernetes/petclinic/petclinic-deployment.yaml`](./kubernetes/petclinic/petclinic-deployment.yaml) configure :
- 2 réplicas pour la haute disponibilité
- Connexion à MySQL via variables d'environnement
- Health checks (liveness & readiness probes)
- Resource limits (CPU/Mémoire)

**⚠️ Important :** Avant d'appliquer, modifiez l'image dans le fichier avec votre username Docker Hub :

```yaml
image: <votre-username>/petclinic:1.0
```

```bash
kubectl apply -f kubernetes/petclinic/petclinic-deployment.yaml
```

#### 3.3.3 : Exposer l'Application

Le fichier [`kubernetes/petclinic/petclinic-service.yaml`](./kubernetes/petclinic/petclinic-service.yaml) expose l'app sur le port 30080.

```bash
kubectl apply -f kubernetes/petclinic/petclinic-service.yaml
```

#### Vérifier PetClinic

```bash
# Surveiller le déploiement
kubectl get pods -n petclinic -w
```

⏱️ Attendez ~60-90 secondes que les pods soient en état `Running` avec `1/1 READY`.

```bash
# Vue d'ensemble complète
kubectl get all -n petclinic
```

### Étape 3.4 : Déploiement Rapide avec Script

Pour automatiser tout le déploiement, utilisez notre script :

```bash
./scripts/deploy.sh
```

Ce script applique automatiquement tous les manifests dans le bon ordre.

---

## Phase 4 : Validation et Tests

### Étape 4.1 : Vérifier l'Infrastructure

```bash
# État de tous les pods
kubectl get pods -n petclinic

# État des services
kubectl get svc -n petclinic

# État du stockage
kubectl get pvc -n petclinic
```

✅ **Résultat attendu :**
```
# Pods
NAME                         READY   STATUS    RESTARTS   AGE
mysql-xxx                    1/1     Running   0          5m
petclinic-xxx                1/1     Running   0          3m
petclinic-yyy                1/1     Running   0          3m

# Services
NAME        TYPE       CLUSTER-IP     PORT(S)        AGE
mysql       ClusterIP  10.96.x.x      3306/TCP       5m
petclinic   NodePort   10.96.y.y      80:30080/TCP   3m
```

### Étape 4.2 : Accéder à l'Application

```bash
# Obtenir l'IP d'un worker
kubectl get nodes -o wide
```

🌐 **Ouvrez dans votre navigateur :**
```
http://192.168.56.11:30080
```
ou
```
http://192.168.56.12:30080
```

Vous devriez voir la page d'accueil de Spring PetClinic ! 🎉

### Étape 4.3 : Tests Fonctionnels

#### Test 1 : Ajouter un Propriétaire

1. Cliquez sur **"Find Owners"**
2. Cliquez sur **"Add Owner"**
3. Remplissez le formulaire :
   - First Name : `John`
   - Last Name : `Doe`
   - Address : `123 Main Street`
   - City : `Springfield`
   - Telephone : `1234567890`
4. Cliquez sur **"Add Owner"**

#### Test 2 : Ajouter un Animal

1. Cliquez sur le nom du propriétaire
2. Cliquez sur **"Add New Pet"**
3. Remplissez :
   - Name : `Rex`
   - Birth Date : `2020-01-01`
   - Type : `dog`
4. Cliquez sur **"Add Pet"**

#### Test 3 : Rechercher les Données

1. Retournez sur **"Find Owners"**
2. Recherchez `Doe`
3. ✅ Vérifiez que John Doe et Rex apparaissent

### Étape 4.4 : Test de Persistance

Vérifions que les données survivent à un redémarrage de MySQL :

```bash
# Supprimer le pod MySQL
kubectl delete pod -n petclinic -l app=mysql

# Surveiller la recréation
kubectl get pods -n petclinic -w
```

Attendez que le nouveau pod soit `Running` (~30 secondes).

🔄 **Rafraîchissez votre navigateur** et recherchez à nouveau "Doe".

✅ **Les données doivent toujours être présentes !** Cela prouve que le PersistentVolume fonctionne.

### Étape 4.5 : Test de Haute Disponibilité

Testons la résilience de l'application :

```bash
# Lister les pods PetClinic
kubectl get pods -n petclinic -l app=petclinic

# Supprimer un pod
kubectl delete pod -n petclinic <nom-du-premier-pod>
```

🌐 **Pendant ce temps, rafraîchissez votre navigateur plusieurs fois.**

✅ **L'application reste accessible !** Le deuxième réplica prend automatiquement le relais.

### Étape 4.6 : Consulter les Logs

```bash
# Logs MySQL
kubectl logs -n petclinic -l app=mysql --tail=50

# Logs PetClinic (tous les pods)
kubectl logs -n petclinic -l app=petclinic --tail=50

# Suivre les logs en temps réel
kubectl logs -n petclinic -l app=petclinic -f
```

Pour quitter le mode suivi, appuyez sur `Ctrl+C`.

---

## Phase 5 : Monitoring

### Étape 5.1 : Installer Metrics Server

```bash
# Déployer Metrics Server
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

Pour un environnement local, désactivez la vérification TLS :

```bash
kubectl edit deployment metrics-server -n kube-system
```

Ajoutez ces arguments dans la section `containers` :

```yaml
- --kubelet-insecure-tls
- --kubelet-preferred-address-types=InternalIP
```

Sauvegardez et quittez (`:wq` dans vim).

### Étape 5.2 : Consulter les Métriques

Attendez environ 30 secondes, puis :

```bash
# Métriques des nœuds
kubectl top nodes
```

**Exemple de sortie :**
```
NAME          CPU(cores)   CPU%   MEMORY(bytes)   MEMORY%
k8s-master    150m         7%     1200Mi          60%
k8s-worker1   200m         10%    1500Mi          75%
k8s-worker2   180m         9%     1400Mi          70%
```

```bash
# Métriques des pods
kubectl top pods -n petclinic
```

**Exemple de sortie :**
```
NAME                         CPU(cores)   MEMORY(bytes)
mysql-xxx                    50m          250Mi
petclinic-xxx                100m         450Mi
petclinic-yyy                95m          440Mi
```

### Étape 5.3 : Monitoring en Continu

Utilisez notre script de monitoring :

```bash
./scripts/monitor.sh
```

Ce script affiche en continu :
- L'utilisation CPU/Mémoire des nœuds
- L'utilisation des pods
- Le statut des pods
- Les services actifs

Pour quitter, appuyez sur `Ctrl+C`.

---

## Automatisation avec Scripts

Pour simplifier les opérations, utilisez les scripts fournis dans [`scripts/`](./scripts/) :

### Build et Deploy

```bash
# Construction de l'image Docker
./scripts/build.sh

# Déploiement complet sur Kubernetes
./scripts/deploy.sh

# Ou tout en une seule commande
./scripts/build.sh && ./scripts/deploy.sh
```

### Monitoring

```bash
# Surveillance en temps réel
./scripts/monitor.sh
```

### Nettoyage

```bash
# Supprimer tous les déploiements
./scripts/cleanup.sh
```

⚠️ **Attention :** Cette commande supprime tout le namespace `petclinic` et ses ressources.

---

## Dépannage

### Problème : Pods en Status "Pending"

**Diagnostic :**
```bash
kubectl describe pod <nom-du-pod> -n petclinic
```

**Causes courantes :**
- ❌ Ressources insuffisantes sur les workers
- ❌ PVC non lié à un PV
- ❌ Image Docker non disponible

**Solution :**
```bash
# Vérifier les ressources disponibles
kubectl top nodes

# Vérifier le PVC
kubectl get pvc -n petclinic
kubectl describe pvc mysql-pvc -n petclinic
```

### Problème : Pods en "CrashLoopBackOff"

**Diagnostic :**
```bash
# Consulter les logs
kubectl logs <nom-du-pod> -n petclinic --previous

# Vérifier les événements
kubectl get events -n petclinic --sort-by='.lastTimestamp'
```

**Causes courantes :**
- ❌ Erreur de connexion à MySQL
- ❌ Configuration incorrecte
- ❌ Image Docker corrompue

**Solution pour PetClinic :**
```bash
# Vérifier que MySQL est accessible
kubectl exec -it -n petclinic <pod-petclinic> -- sh
nc -zv mysql 3306

# Vérifier les variables d'environnement
kubectl exec -it -n petclinic <pod-petclinic> -- env | grep SPRING
```

### Problème : MySQL ne démarre pas

**Diagnostic :**
```bash
kubectl logs -n petclinic -l app=mysql
kubectl describe pod -n petclinic -l app=mysql
```

**Causes courantes :**
- ❌ PVC non créé ou non bound
- ❌ Permissions insuffisantes sur le volume
- ❌ Mot de passe root invalide

**Solution :**
```bash
# Vérifier le PVC
kubectl get pvc -n petclinic
kubectl describe pvc mysql-pvc -n petclinic

# Recréer le Secret si nécessaire
kubectl delete secret mysql-secret -n petclinic
kubectl apply -f kubernetes/mysql/mysql-secret.yaml
```

### Problème : Impossible d'accéder à l'Application

**Vérifications :**
```bash
# 1. Vérifier que le service existe
kubectl get svc -n petclinic

# 2. Vérifier les endpoints
kubectl get endpoints -n petclinic

# 3. Tester depuis un pod
kubectl run -it --rm debug --image=busybox --restart=Never -n petclinic -- sh
wget -O- http://petclinic
```

**Solution :**
```bash
# Alternative : Port-forward pour tester
kubectl port-forward -n petclinic svc/petclinic 8080:80
```

Puis ouvrez : `http://localhost:8080`

### Problème : Metrics Server ne fonctionne pas

**Solution :**
```bash
# Vérifier l'état de Metrics Server
kubectl get pods -n kube-system | grep metrics

# Redémarrer Metrics Server
kubectl rollout restart deployment metrics-server -n kube-system

# Attendre 30 secondes puis retester
kubectl top nodes
```

### Commandes de Nettoyage

```bash
# Supprimer uniquement l'application
kubectl delete -f kubernetes/petclinic/

# Supprimer uniquement MySQL
kubectl delete -f kubernetes/mysql/

# Supprimer tout le namespace (⚠️ Destructif)
kubectl delete namespace petclinic

# Redémarrer complètement le cluster
vagrant reload
```

---

## 📞 Support

Si vous rencontrez des problèmes non couverts par ce guide :

1. 📋 Vérifiez les logs : `kubectl logs -n petclinic <pod-name>`
2. 🔍 Consultez les événements : `kubectl get events -n petclinic`
3. 📖 Lisez la [documentation d'architecture](./docs/architecture.md)
4. 📸 Prenez des screenshots pour documenter le problème

---

## 🎯 Prochaines Étapes

Une fois votre déploiement fonctionnel :

1. ✅ Prenez des **screenshots** pour [`docs/screenshots/`](./docs/screenshots/)
2. ✅ Documentez votre **architecture** dans [`docs/architecture.md`](./docs/architecture.md)
3. ✅ Complétez le **README principal** avec vos résultats
4. ✅ Testez le **script de nettoyage** : `./scripts/cleanup.sh`
