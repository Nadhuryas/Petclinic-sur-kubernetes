# Spring PetClinic sur Kubernetes

Déploiement d'une application Spring Boot sur un cluster Kubernetes **single-node** avec haute disponibilité et persistance des données.

---

## 📋 À Propos

Ce projet démontre le déploiement d'une application **Spring Boot** (PetClinic) sur Kubernetes avec :
- Architecture multi-tiers (application + base de données)
- Haute disponibilité (2 réplicas)
- Persistance des données (MySQL avec volume)
- Gestion sécurisée des credentials (Secrets K8s)
- Monitoring des ressources

Le déploiement s'effectue sur un **cluster Kubernetes single-node local** provisionné avec Vagrant (1 VM), idéal pour le développement et les tests.

---

## 🎯 Objectifs

- ✅ Conteneuriser une application Java/Spring Boot
- ✅ Déployer une stack complète sur Kubernetes
- ✅ Implémenter la persistance des données
- ✅ Configurer la haute disponibilité (2 pods applicatifs)
- ✅ Sécuriser les credentials avec Secrets
- ✅ Mettre en place du monitoring basique

---

## 🛠️ Stack Technique

| Composant | Technologie | Version |
|-----------|-------------|---------|
| **Application** | Spring PetClinic (Java) | Latest |
| **Base de données** | MySQL | 8.0 |
| **Conteneurisation** | Docker | 20.10+ |
| **Orchestration** | Kubernetes (Kind) | 1.28+ |
| **Provisionnement** | Vagrant + VirtualBox | 2.3+ / 7.0+ |
| **OS** | Ubuntu | 22.04 |

---

## ⚙️ Prérequis

Avant de commencer, installez les outils suivants sur votre machine :

- **Vagrant** 2.3+ → [Télécharger](https://www.vagrantup.com/downloads)
- **VirtualBox** 7.0+ → [Télécharger](https://www.virtualbox.org/wiki/Downloads)
- **Git** 2.30+ → [Télécharger](https://git-scm.com/downloads)

**Configuration minimale :**
- RAM : 4 GB
- CPU : 2 cœurs
- Stockage : 20 GB libre

---

## 🚀 Installation et Déploiement

### Étape 1 : Cloner le Repository

```bash
git clone https://github.com/votre-username/petclinic-k8s.git
cd petclinic-k8s
```

### Étape 2 : Provisionner l'Infrastructure

Le [`Vagrantfile`](./Vagrantfile) crée automatiquement **1 VM** :
- **petclinic-k8s** (192.168.56.10) - Single-node Kubernetes cluster

```bash
# Démarrer la VM (prend 5-10 minutes)
vagrant up

# Vérifier l'état
vagrant status

# Se connecter à la VM
vagrant ssh
```

### Étape 3 : Vérifier le Cluster Kubernetes

```bash
# Dans la VM, vérifier que Kubernetes est prêt
kubectl get nodes

# Vérifier les pods système
kubectl get pods -A
```

**Résultat attendu :**
```
NAME                        STATUS   ROLES           AGE
petclinic-control-plane     Ready    control-plane   5m
```

### Étape 4 : Déployer l'Application

Le script [`deploy.sh`](./scripts/deploy.sh) applique tous les manifests Kubernetes dans le bon ordre.

```bash
# Dans la VM, lancer le déploiement complet
cd /vagrant
./scripts/deploy.sh
```

**Ce script va :**
1. Créer le namespace `petclinic-dev`
2. Créer les Secrets (credentials MySQL)
3. Déployer MySQL avec PersistentVolumeClaim (5Gi)
4. Déployer PetClinic (2 réplicas)
5. Exposer l'application via Service

**Surveiller le déploiement :**
```bash
# Suivre en temps réel
kubectl get pods -n petclinic-dev -w

# Vérifier le statut final
kubectl get all -n petclinic-dev
```

**Résultat attendu :**
```
NAME                                   READY   STATUS    RESTARTS   AGE
pod/mysql-backend-xxx                 1/1     Running   0          2m
pod/petclinic-deployment-xxx          1/1     Running   0          1m
pod/petclinic-deployment-yyy          1/1     Running   0          1m

NAME                        TYPE        CLUSTER-IP     PORT(S)    AGE
service/mysql-service       ClusterIP   10.96.x.x      3306/TCP   2m
service/petclinic-service   ClusterIP   10.96.y.y      80/TCP     1m
```

### Étape 5 : Accéder à l'Application

**Méthode recommandée : Port-Forward**
```bash
# Dans la VM
kubectl port-forward -n petclinic-dev svc/petclinic-service 8080:80

# Depuis VOTRE machine (pas la VM), ouvrir :
# http://localhost:8080
```

**Méthode alternative : Via NodePort (si configuré)**
```bash
# Vérifier le NodePort
kubectl get svc petclinic-service -n petclinic-dev

# Accéder via l'IP de la VM + NodePort
# http://192.168.56.10:<NodePort>
```

---

## 📁 Structure du Projet

```
petclinic-k8s/
├── README.md                    # Ce fichier
├── Vagrantfile                  # Configuration de la VM single-node
├── kubernetes/
│   ├── namespace.yaml           # Namespace petclinic-dev
│   ├── mysql/
│   │   ├── mysql-secret.yaml    # Credentials MySQL
│   │   ├── mysql-pvc.yaml       # Volume persistant (5Gi)
│   │   ├── mysql-deployment.yaml # Déploiement MySQL
│   │   └── mysql-service.yaml   # Service ClusterIP
│   ├── petclinic/
│   │   ├── petclinic-configmap.yaml    # Configuration app
│   │   ├── petclinic-deployment.yaml   # Déploiement app (2 réplicas)
│   │   └── petclinic-service.yaml      # Service
│   └── ingress/
│       └── petclinic-ingress.yaml      # (Optionnel) Ingress
├── scripts/
│   ├── deploy.sh                # Déploiement complet
│   ├── cleanup.sh               # Nettoyage des ressources
│   └── monitor.sh               # Monitoring en temps réel
└── docs/
    ├── architecture.md          # Documentation architecture
    ├── deployment-guide.md      # Guide détaillé
    └── screenshots/             # Captures d'écran
```

---

## ✅ Tests et Validation

### Test 1 : Vérifier les Pods

```bash
kubectl get pods -n petclinic-dev
```

**Statut attendu :**
- 3 pods au total (1 MySQL + 2 PetClinic)
- Tous les pods en `Running`
- Colonne `READY` : `1/1`

### Test 2 : Haute Disponibilité

Ce test vérifie que l'application reste accessible même si un pod tombe.

```bash
# Supprimer un pod PetClinic
PETCLINIC_POD=$(kubectl get pods -n petclinic-dev -l app=petclinic -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod $PETCLINIC_POD -n petclinic-dev

# L'application reste accessible via l'autre pod
# Vérifier la recréation automatique
watch kubectl get pods -n petclinic-dev
```

**Explication :** Le Deployment maintient toujours 2 réplicas. Kubernetes recrée automatiquement les pods supprimés.

### Test 3 : Persistance des Données

Ce test vérifie que les données MySQL survivent au redémarrage.

```bash
# Supprimer le pod MySQL
kubectl delete pod -n petclinic-dev -l app=mysql

# Attendre la recréation
sleep 30

# Vérifier que les données persistent
# (L'application devrait toujours afficher les données existantes)
```

### Test 4 : Monitoring des Ressources

```bash
# Voir l'utilisation CPU/RAM
kubectl top pods -n petclinic-dev

# Voir les logs
kubectl logs -n petclinic-dev -l app=petclinic --tail=10
```

---

## 🔧 Commandes Utiles

### Déploiement
```bash
# Déployer tout
./scripts/deploy.sh

# Déployer étape par étape
kubectl apply -f kubernetes/namespace.yaml
kubectl apply -f kubernetes/mysql/ -n petclinic-dev
kubectl apply -f kubernetes/petclinic/ -n petclinic-dev
```

### Monitoring
```bash
# Voir l'état des pods
kubectl get pods -n petclinic-dev -o wide

# Voir les logs d'un pod
kubectl logs -n petclinic-dev <pod-name>

# Voir les événements
kubectl get events -n petclinic-dev --sort-by='.lastTimestamp'
```

### Debug
```bash
# Décrire un pod (pour voir les erreurs)
kubectl describe pod -n petclinic-dev <pod-name>

# Tester la connexion MySQL
kubectl exec -n petclinic-dev -it <petclinic-pod> -- curl mysql-service:3306

# Vérifier les secrets
kubectl get secret -n petclinic-dev
```

---

## 🧹 Nettoyage

### Supprimer le Déploiement
```bash
# Supprimer tout le namespace
kubectl delete namespace petclinic-dev

# OU utiliser le script
./scripts/cleanup.sh
```

### Gérer la VM
```bash
# Arrêter la VM
vagrant halt

# Redémarrer
vagrant up

# Supprimer
vagrant destroy -f
```

---

## 🐛 Dépannage Courant

### "CreateContainerConfigError" sur MySQL
```bash
# Vérifier le secret
kubectl get secret mysql-secret -n petclinic-dev -o yaml

# Recréer le secret
kubectl delete secret mysql-secret -n petclinic-dev
kubectl apply -f kubernetes/mysql/mysql-secret.yaml
```

### "CrashLoopBackOff" sur PetClinic
```bash
# Voir les logs
kubectl logs -n petclinic-dev -l app=petclinic --tail=20

# Vérifier que MySQL est prêt
kubectl get pods -n petclinic-dev -l app=mysql

# Simplifier l'URL MySQL dans la ConfigMap
# Utiliser "mysql-service" au lieu du FQDN complet
```

### Accès à l'application
```bash
# Utiliser port-forward
kubectl port-forward svc/petclinic-service 8080:80 -n petclinic-dev
# Puis http://localhost:8080
```

---

## 📚 Ressources

- [Documentation Kubernetes](https://kubernetes.io/docs/)
- [Spring PetClinic](https://github.com/spring-projects/spring-petclinic)
- [Kind (Kubernetes in Docker)](https://kind.sigs.k8s.io/)
- [Vagrant Documentation](https://www.vagrantup.com/docs)

---

**Note :** Cette configuration single-node utilise **Kind** (Kubernetes in Docker) pour un cluster Kubernetes léger et rapide à déployer, idéal pour le développement et les tests.
```
