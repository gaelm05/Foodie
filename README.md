**FOODIE**

An iOS app that takes the guesswork out of dining out. Search for restaurants near you, save the ones you want to try, scan a menu with your camera, and see which dishes match your tastes.
Built with SwiftUI, SwiftData, MapKit, Vision, and Supabase.

Status: actively in development. Built in public.

<img width="100" height="200" alt="Simulator Screenshot - iPhone 17 Pro - 2026-12-14 at 14 05 17" src="https://github.com/user-attachments/assets/0afd76b1-e380-498f-9c02-c02f46b263e0" />
<img width="100" height="200" alt="Simulator Screenshot - iPhone 17 Pro - 2026-12-14 at 14 02 24" src="https://github.com/user-attachments/assets/05228474-4d8c-4e6b-91ff-57ba5090b890" />
<img width="100" height="200" alt="Simulator Screenshot - iPhone 17 Pro - 2026-12-14 at 14 02 55" src="https://github.com/user-attachments/assets/6ed3e112-f107-4337-9cb9-3e761eaccc72" />
<img width="100" height="200" alt="Simulator Screenshot - iPhone 17 Pro - 2026-12-14 at 14 02 49" src="https://github.com/user-attachments/assets/693174d0-d279-4f87-9cb7-3d666a934cfd" />
<img width="100" height="200" alt="Simulator Screenshot - iPhone 17 Pro - 2026-12-14 at 14 03 17" src="https://github.com/user-attachments/assets/1456fae5-6d1b-4c48-919e-c7c39d10b5ce" />
<img width="100" height="200" alt="Simulator Screenshot - iPhone 17 Pro - 2026-12-14 at 14 03 09" src="https://github.com/user-attachments/assets/8af351bf-89aa-461a-9a77-79af49834a6a" />

Features
  - Accounts and onboarding: Email sign-up and login through Supabase Auth, with a short survey on first sign-up (proteins, cuisines, dining priorities). Preferences can be edited later from the Profile tab.

  - Restaurant search: MapKit autocomplete, biased to the user's location, fills in name, address, coordinates, phone, and website.

  - Saved list: Save places you plan to visit, mark them visited, add notes, and open them in Apple Maps.

  - Menu scanner: Scan a menu with the document camera or pick photos. Text is recognized on-device with Apple's Vision framework, parsed into dishes and prices, and shown on a review screen so the user can correct mistakes before saving.

  - Protein tagging: Dishes are tagged Chicken, Steak, Fish, or Vegetarian by a keyword tagger. Tags are editable, and dishes that match the user's survey answers are starred and sorted first.

  - For You tab: Nearby recommendations built from several MapKit searches, ranked by the user's protein picks, cuisine picks, and priorities (distance, food variety). Saved restaurants with matching dishes get a boost.

  - Cloud sync: Preferences, saved restaurants, and menu items sync to Supabase per user, with SwiftData as the local copy so the app still works offline.

Tech stack

  UI :SwiftUI
  
  Local storage: SwiftData
  
  Backend: Supabase (Auth, Postgres, Row Level Security)
  
  Supabase client: supabase-swift
  
  Location and search: MapKit, CoreLocation
  
  Text recognition: Vision, VisionKit
  
  Language: Swift, Swift Concurrency (async/await)
  
Architecture

    Foodie/
    ├── FoodieApp.swift              App entry point, SwiftData container
    ├── ContentView.swift            Auth gate: login → survey → main app
    ├── AuthService.swift            Sign up, log in, log out, session restore
    ├── SupabaseManager.swift        Shared Supabase client
    ├── Secrets.swift                Project URL and key (gitignored)
    ├── Models.swift                 SwiftData models
    ├── PreferencesView.swift        Onboarding survey and edit screen
    ├── PreferencesService.swift     Preferences sync
    ├── SyncService.swift            Restaurant and menu item sync
    ├── MainTabView.swift            Saved list, add-restaurant flow, profile
    ├── RestaurantDetailView.swift   Details, menu, tag editing
    ├── PlaceSearchModel.swift       MapKit autocomplete with location bias
    ├── RecommendationsModel.swift   Nearby search and ranking
    ├── RecommendationsView.swift    For You tab
    ├── MenuScanner.swift            Vision OCR and dish parsing
    ├── DocumentScannerView.swift    VisionKit camera wrapper
    ├── MenuScanButton.swift         Scan entry point
    ├── MenuScanReviewView.swift     Review and save scanned dishes
    └── ProteinTagger.swift          Keyword-based protein tagging


How data flows

  - SwiftData is the local source of truth for the UI. Every record has a client-generated remoteID (lowercase UUID), so it can be uploaded at any time, even if created offline.
  - On login, the app pulls anything missing from Supabase, then pushes local records up (upsert).
  - On change (add, edit, delete), the app pushes to Supabase in the background.
  - Row Level Security on every table limits each user to their own rows. The app only ships the publishable key.\


Getting started:

Requirements

-  Xcode 26 or later
iOS 26 simulator or device
- A free Supabase project
1. Clone
   
    git clone https://github.com/gaelm05/Foodie.git
cd Foodie
2. Add supabase keys
    Copy the example file and fill in your own values keeping it hidden from public :

        enum Secrets {
            static let supabaseURL = "https://YOUR-PROJECT.supabase.co"
            static let supabasePublishableKey = "sb_publishable_YOUR_KEY"
        }
3. Create the datebase
    In the Supabase SQL Editor, run:
   
        create table public.preferences (
          user_id uuid primary key references auth.users(id) on delete cascade,
          protein_preferences text[] not null default '{}',
          cuisine_preferences text[] not null default '{}',
          dining_priorities text[] not null default '{}',
          has_completed_setup boolean not null default false,
          updated_at timestamptz not null default now()
        );
        
        create table public.saved_restaurants (
          id uuid primary key default gen_random_uuid(),
          user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
          name text not null,
          address text not null default '',
          cuisine text not null default '',
          notes text not null default '',
          date_saved timestamptz not null default now(),
          has_visited boolean not null default false,
          latitude double precision,
          longitude double precision,
          phone_number text,
          website text
        );
        
        create table public.menu_items (
          id uuid primary key default gen_random_uuid(),
          restaurant_id uuid not null references public.saved_restaurants(id) on delete cascade,
          name text not null,
          price text not null default '',
          details text not null default '',
          protein_tags text[]
        );
        
        alter table public.preferences enable row level security;
        alter table public.saved_restaurants enable row level security;
        alter table public.menu_items enable row level security;
        
        create policy "own preferences" on public.preferences
          for all using (user_id = (select auth.uid()))
          with check (user_id = (select auth.uid()));
        
        create policy "own restaurants" on public.saved_restaurants
          for all using (user_id = (select auth.uid()))
          with check (user_id = (select auth.uid()));
        
        create policy "own menu items" on public.menu_items
          for all using (exists (
            select 1 from public.saved_restaurants r
            where r.id = restaurant_id and r.user_id = (select auth.uid())))
          with check (exists (
            select 1 from public.saved_restaurants r
            where r.id = restaurant_id and r.user_id = (select auth.uid())));
        
        grant select, insert, update, delete on public.preferences to authenticated;
        grant select, insert, update, delete on public.saved_restaurants to authenticated;
        grant select, insert, update, delete on public.menu_items to authenticated;

4. Configure auth

    In Authentication → Sign In / Providers, keep Allow new users to sign up on. For development you can turn Confirm email off for testing and local use.

5. Run
   
    Open Foodie.xcodeproj, choose an iPhone simulator, and press Cmd + R. In the simulator, set a location with Features → Location → Custom Location.
    The camera scanner needs a real iPhone. In the simulator, use Choose from photos.


Known limitations

Menu parsing is heuristic and works best on single-column menus with prices at the end of each line. The review screen exists because scans are never perfect.
Protein tags are keyword-based estimates, not dietary or allergy guarantees.
MapKit does not provide ratings, price level, or menus, so the Price and Ambiance survey answers are collected but not yet used in ranking.
Sync is last-write-wins and has no retry queue. If two devices edit the same record, the later push overwrites the other.

Roadmap

[ ] Shared menu catalog, so one user's scanned menu can be imported by others

[ ] LLM-assisted menu parsing and tagging through a Supabase Edge Function (API key kept server-side)

[ ] Pexels API integration to have stock web photos from dishes if no user photos are available. 

[ ] Per-row updated_at for proper conflict handling

[ ] Clear local data on logout

[ ] Sign in with Apple

[ ] Use a richer data source for price and ambiance

Author

Gael Martinez

https://github.com/gaelm05










