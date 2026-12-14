# Spec Delta

## Purpose

On Varanus, the system location service (GeoClue) is installed for apps that use it but
gives out no location until the user turns it on. This holds for every desktop edition.

## ADDED Requirements

### Requirement: Location lookups off by default
On a fresh install, GeoClue SHALL give no location to an app that asks, and SHALL NOT
contact a network location service or the modem. This SHALL hold on every desktop
edition, and SHALL NOT depend on the CPU target or on Secure Boot.
Verified by: not yet. Planned: an /experiment in a Tumbleweed container (geoclue2 2.8.2
with the Varanus drop-in, `where-am-i` demo, no outgoing request), recorded in
`docs/research/geoclue.md`.

#### Scenario: App asks for a location
- **WHEN** an app requests a location from GeoClue on a fresh install
- **THEN** it gets no location
- **AND** GeoClue sends no request to a network location service

#### Scenario: Static location
- **WHEN** the user has not written `/etc/geolocation`
- **THEN** no source gives a location

### Requirement: The user can turn location lookups on
A drop-in of the user's in GeoClue's configuration directory SHALL turn location sources
back on. A package update SHALL keep the user's drop-in and its effect.
Verified by: not yet. Planned: the same experiment, with a user drop-in that enables the
IP and Wi-Fi sources, before and after reinstalling the package that ships the Varanus
drop-in.

#### Scenario: Override
- **WHEN** the user adds a drop-in that sorts after the Varanus one and enables the Wi-Fi source
- **THEN** GeoClue uses the Wi-Fi source again

#### Scenario: Update keeps the override
- **WHEN** the package that ships the Varanus drop-in is updated
- **THEN** the user's drop-in is unchanged and location lookups stay on
