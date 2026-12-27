# How the app is put together

One university, thirteen people, one phone. Whatever one of them does, the others hear about,
because they all look at the same campus. That idea explains most of the code.

```
        lib/app              start, tabs, the change from one role to another
           │
      lib/features           one folder per role, and shared/ for what everybody has
           │  read stores, call their actions
        lib/core
   ui · slips · scene ·      the kit: pages and buttons, paper, painted places,
   props · motion · design   things, movement, colours and type
           │
     lib/core/campus         the university: one store per desk, the clock, the inbox
```

Features know the kit and the campus. They do not know each other: whatever two of them need goes
into `lib/core` or `lib/features/shared`. A feature imports `core/core.dart` and nothing else from
the core.

## The campus

[`Campus`](../lib/core/campus/campus.dart) holds one store for each desk of the university:
`OutpassStore`, `CanteenStore`, `LibraryStore` and so on. A store is a
[`CampusStore`](../lib/core/campus/store.dart), a `ChangeNotifier` with three rules:

1. Widgets read it with `context.watch<OutpassStore>()` and never change what they get.
2. Every change is an action of the store, such as `consent(id)`. An action checks whether it is
   possible at all, because two people may do the same thing at the same time, and does nothing if
   not.
3. An action ends with `commit()`, which tells the listeners and saves the campus a little later.

A store may call another one. When the warden stamps an outpass, `OutpassStore` writes to the inbox
of the student and the guardian through `InboxStore`.

**Time.** Only the clock of the campus calls `DateTime.now()`. Everything else asks `campus.clock`, so
the whole university can be moved to another hour, by a finger in the settings or by a test.

**The example day.** `seed()` fills a store with a day in progress. The same numbers come out on
every phone, because chance comes from [`Dice`](../lib/core/campus/store.dart), which always throws
the same. A new day starts afresh.

**Everybody else.** [`LiveCampus`](../lib/core/campus/live.dart) plays the people you are not: the
kitchen cooks, buses run, somebody writes back. It uses the same actions as the screens. Tests and
the switch "Living campus" turn it off.

## The way of a slip

1. Ira fills in a pad. The form is a widget in `lib/features/student/outpass`; at the end it calls
   `campus.outpass.request(...)`.
2. The store makes the slip, puts a message into the inbox of the guardian, and commits.
3. The message carries an [`AppLink`](../lib/core/campus/link.dart), here `outpass` and the number
   of the slip. A link says *what* to open and never *which page*, because a pass looks different to
   a student and to a guard.
4. The page of the slip shows whose turn it is with a [`Handoff`](../lib/core/ui/handoff.dart). A
   tap on it changes the role and opens the same link there.

## A role

A role is a [`RoleModule`](../lib/core/ui/module.dart): its tabs, the pages it has for links, and
the things it can do, which the search finds. The shell adds the Campus tab.

To add one, start at the top and follow the errors:

1. Add a value to `Role` in [`people.dart`](../lib/core/campus/people.dart), a person to the example
   campus, and that person to `Cast.byRole`.
2. Give it a look in [`role_look.dart`](../lib/core/design/role_look.dart): a flower, a sign, and
   colours for day and night. The flowers are described in numbers in
   [`blossom_spec.dart`](../lib/core/blossom/blossom_spec.dart).
3. Write `lib/features/<role>/<role>_module.dart` with two or three tabs, and name it in
   [`registry.dart`](../lib/app/registry.dart).
4. Put the role into a group of [`RoleList`](../lib/features/shared/me/roles/role_list.dart).

The analyzer points at every `switch` that does not know the new role yet, and
`flutter test test/app` opens every tab, link and search phrase of all roles, the new one included.

## A desk

For something the university does not do yet, such as a gym:

1. Write a `GymStore extends CampusStore` with its records, `seed()`, `toJson()` and `fromJson()`.
2. Add it to `Campus` and to its list of `stores`. Order matters there: people come first and the
   inbox last, because the others look things up while they are filled.
3. If messages lead to it, add a kind to `LinkKind` and a page to `shared_module.dart` for the roles
   that have none of their own. A test makes sure that every role has a page for every link.

## Painted places

Each home is one scene, painted in code, that shows what is really going on: who waits at the gate,
what hangs on the rail, which windows are lit. Painters take plain values and a clock.

- **`Ambient`** is one clock for everything that sways or drifts. It ticks only while somebody is
  looking, and stands still when the phone asks for less motion.
- **`context.calm`** is true when animations should not run. Every scene has to look good then.
- **`Glide`** moves the rows of a list out of the way when one comes or goes.
- **`Press`** makes a button out of anything: it gives way under the finger, has a large enough target
  and a name for screen readers. Things inside a painted scene handle the finger themselves, and say
  with `Semantics` what they are.

## Two packages that may surprise you

`material_ui` and `cupertino_ui` are the Material and Cupertino widgets of Flutter, which now live
in packages of their own. Import `package:material_ui/material_ui.dart` where older code has
`package:flutter/material.dart`.

## Connecting a server

There is no network code. The stores are the place for it, and the screens stay as they are:

- **Loading.** `Campus.open` reads the saved day. Let it fetch each store from your API instead and
  hand the answer to `fromJson`, which replaces what is there and tells the listeners.
- **Sending.** Each action changes the campus at once and then calls `commit()`. That is the place to
  send it, and to take it back when the server says no.
- **Hearing from others.** When your server reports a change, pass the new state of that store to
  `fromJson`. Then stop `LiveCampus`, for the others are real now.
- **Signing in.** `Session.enter` accepts anybody. Ask for a password there, and let the server say
  which role somebody has. The phone must not decide that.

Keep in mind that the example keeps everything on the phone, including what a role does not show. A
real server has to send each person only what they may see: a phone can always be read by its owner.
