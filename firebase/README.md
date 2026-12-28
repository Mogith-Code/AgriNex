# Firebase

Only the backend writes to Firestore and Storage. The app and the admin panel can only read what the rules allow. The app sends commands to its own device in the Realtime Database.

## Set up a project

Needs the Firebase CLI (`npm install -g firebase-tools`) and the Google Cloud CLI. Replace `my-project` with the project's ID.

```powershell
cd firebase; firebase deploy --project my-project --only firestore,database,storage
```

First admin: add the person under Authentication in the Firebase console, then run

```powershell
gcloud auth application-default login
```
```powershell
backend/.venv/Scripts/python tool/firebase_people.py admin --project my-project --email name@example.com
```

Sample people for a demo (never in a project with real people, the script stops there):

```powershell
backend/.venv/Scripts/python tool/firebase_people.py seed --project my-project
```

It asks for one password for all of them, and saves it nowhere else. They sign in with `farmer-1@agrinex.example`, `officer-1@agrinex.example` and so on. Nobody can own these addresses. `remove` instead of `seed` takes the sample people out again.

## Tests

They need Java 25 or newer. They run on this computer and never touch a real project.

```powershell
cd firebase; npm install --ignore-scripts
```
```powershell
npm run rules
```
```powershell
npm run backend
```

`rules` checks who can read and write what. `backend` runs the backend tests on the Firestore and sign-in emulators.
