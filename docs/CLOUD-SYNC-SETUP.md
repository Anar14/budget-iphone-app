# Setting up Google sign-in and cloud sync (Firebase, free)

This is done once, on your Windows PC, in a web browser. It takes about 15 minutes.
Everything here is on Firebase's free **Spark** plan. Never click **Upgrade** or **Blaze**, and never add a
payment card: without a card, Google cannot charge you anything. If you go over the free limits
(you won't: they're about 50,000 reads and 20,000 writes a day), syncing simply pauses until the next day.

At the end you send three short values back in the chat. They are not passwords: they only say *which*
Firebase project the app talks to. Your data is protected by the security rules in step 4, which let only you
read and change your own budget.

## 1. Create the Firebase project

1. Open <https://console.firebase.google.com> and sign in with the Gmail account you want to use.
2. Click **Create a project** (or **Add project**).
3. Name it `qepik-qurus` (any name works). Click **Continue**.
4. Turn **Google Analytics off**. It isn't needed. Click **Create project**, wait, then **Continue**.
5. If it asks to turn on Gemini in Firebase, you can skip it.

## 2. Add the website as an app and copy its settings

1. On the project's start page, click the **</>** (Web) icon, under "Get started by adding Firebase to your app".
   (Later you can find it under the gear icon → **Project settings** → **Your apps**.)
2. App nickname: `Qepik-qurus web`. Leave "Firebase Hosting" **unticked**. Click **Register app**.
3. You'll see a code block with `const firebaseConfig = { ... }`. Copy these two values somewhere:
   - `apiKey` (looks like `AIzaSy...`)
   - `projectId` (looks like `qepik-qurus-1a2b3`)
4. Click **Continue to console**. You don't need to install anything.

## 3. Turn on Google sign-in

1. In the left menu, open **Build → Authentication** (or **Security → Authentication**), then **Get started**.
2. On the **Sign-in method** tab, click **Google**, then switch **Enable** on.
3. Pick your Gmail as the **Project support email**. Click **Save**.
4. Click **Google** again and open **Web SDK configuration**. Copy the **Web client ID**
   (ends in `.apps.googleusercontent.com`). That's the third value.

## 4. Create the database and lock it to you

1. In the left menu, open **Build → Firestore Database** (or **Databases & Storage → Firestore**), then **Create database**.
2. If it asks for an edition, choose **Standard**.
3. Location: pick one in Europe, for example **eur3 (Europe)**. This can't be changed later. Click **Next**.
4. Choose **Start in production mode**. Click **Create**.
5. When the database opens, go to the **Rules** tab. Delete everything in the box and paste this:

   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /users/{uid}/{document=**} {
         allow read, write: if request.auth != null && request.auth.uid == uid;
       }
     }
   }
   ```

6. Click **Publish**.

## 5. Allow the website's sign-in page

The app opens Google's sign-in page itself and comes back to a small page on the website. Google has to be told
that page is allowed.

1. Open <https://console.cloud.google.com/apis/credentials>. At the top, make sure your Firebase project
   (`qepik-qurus`) is selected.
2. Under **OAuth 2.0 Client IDs**, click **Web client (auto created by Google Service)**.
   (If Google sends you to "Google Auth Platform → Clients", it's the same list.)
3. Under **Authorized JavaScript origins**, click **Add URI** and paste:
   `https://anar14.github.io`
4. Under **Authorized redirect URIs**, click **Add URI** and paste exactly:
   `https://anar14.github.io/budget-iphone-app/auth.html`
5. Click **Save**. It can take a few minutes to start working.

## 6. Send the three values

Paste these in the chat:

```
apiKey:       AIzaSy...
projectId:    qepik-qurus-....
webClientId:  ....apps.googleusercontent.com
```

and say that the rules (step 4) and the redirect page (step 5) are saved. They'll be put into the app,
and the website and the iPhone app will get a **Sign in with Google** button in Settings.

### Good to know

- GitHub may email you that a "Google API key" is visible in the repository. For Firebase that's expected and
  safe: the key only identifies the project, and the security rules decide who can read what.
- You can see your data any time in Firebase → Firestore Database → Data → `users`.
- To stop syncing, sign out in the app. Your data stays on the device. To delete it from the cloud, delete your
  folder under `users` in the Firestore Data tab.
