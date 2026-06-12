import SwiftUI
import AppKit

/// Onboarding bij eerste start: wat doet PitWall, en waarom werkt het.
struct OnboardingView: View {
    let onFinish: () -> Void
    @State private var page = 0
    private let pageCount = 4

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                Group {
                    switch page {
                    case 0: introPage
                    case 1: sciencePage
                    case 2: setupsPage
                    default: quickStartPage
                    }
                }
                .padding(28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider().opacity(0.4)
            footer
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
        }
        .frame(width: 560, height: 600)
    }

    // MARK: - Pagina 1: het F1-verhaal

    private var introPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "flag.checkered.2.crossed")
                .font(.system(size: 44))
                .foregroundStyle(.primary)
                .padding(.bottom, 4)

            Text("Luister als een race engineer")
                .font(.system(size: 26, weight: .bold))

            Text("Aan de pitmuur in de Formule 1 volgen engineers meerdere audiokanalen **tegelijk** — de coureur op het ene oor, de strateeg en de telemetrie op het andere. Zo missen ze niets en maken ze in milliseconden de call die de race wint.")

            Text("PitWall geeft jou diezelfde techniek. Stuur elke app naar z'n eigen oor: de keynote rechts, je muziek links, de call in het midden. Jouw brein doet de rest — en dat is geen gimmick, maar bewezen neurowetenschap. Daarover op de volgende pagina meer.")

            highlightCard(
                icon: "headphones",
                title: "Eén paar oortjes, meerdere kanalen",
                text: "Per app bepaal je links/rechts (of alles ertussenin) en het volume — onafhankelijk van elkaar."
            )
        }
    }

    // MARK: - Pagina 2: de wetenschap

    private var sciencePage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Waarom dit werkt")
                .font(.system(size: 26, weight: .bold))

            Text("Drie effecten uit de auditieve neurowetenschap maken ruimtelijk gescheiden luisteren zoveel effectiever dan alles door elkaar:")

            scienceCard(
                number: "1",
                title: "Spatial Release from Masking",
                text: "Als spraak en muziek gemengd uit beide oren komen, maskeren ze elkaar en moet je brein zwoegen om ze te scheiden. Komt de muziek van links en de spraak van rechts, dan plaatst je brein ze op verschillende locaties in de ruimte — en kan het 't ongewenste kanaal moeiteloos onderdrukken."
            )

            scienceCard(
                number: "2",
                title: "Dichotisch luisteren",
                text: "Twee verschillende streams, één per oor, is een klassiek paradigma uit het aandachtsonderzoek. Je selectieve aandacht 'klikt' vast op de hoofdstream (de keynote), terwijl de andere stream automatisch en op de achtergrond verwerkt wordt — zonder je werkgeheugen te belasten."
            )

            scienceCard(
                number: "3",
                title: "Muziek als anker",
                text: "Achtergrondmuziek reguleert je arousal: het houdt je alert, dempt stress en voorkomt mind-wandering. Maar mét lyrics door dezelfde kanalen als spraak concurreert het om je taalcentra. Fysiek gescheiden krijg je het focusvoordeel zónder de talige interferentie."
            )
        }
    }

    // MARK: - Pagina 3: setups & pro-tips

    private var setupsPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Voorbeeld-setups")
                .font(.system(size: 26, weight: .bold))

            highlightCard(
                icon: "rectangle.split.2x1",
                title: "Dual monitor",
                text: "Koppel de audio aan het scherm: de bron op je linkerscherm naar je linkeroor, rechterscherm naar rechts. Je ogen en oren wijzen dan dezelfde kant op — je brein hoeft niets meer te 'hermappen'."
            )

            highlightCard(
                icon: "rectangle.split.3x1",
                title: "Triple monitor",
                text: "Links hard naar links, het middenscherm op pan 0 (beide oren), rechts hard naar rechts. Een volwaardige mix, precies zoals aan de pitmuur."
            )

            highlightCard(
                icon: "phone.and.waveform",
                title: "Call + muziek",
                text: "Teams-call rechts op vol volume, instrumentale playlist links op 30%. Jij blijft scherp én verstaat elk woord."
            )

            Text("Pro-tips uit het onderzoek")
                .font(.headline)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 8) {
                tipRow("Stuur **spraak naar je rechteroor**: de meeste mensen hebben een rechteroor-voordeel voor taal, omdat dat oor directer aansluit op de taalcentra in de linkerhersenhelft.")
                tipRow("Kies muziek **zonder zang**, of juist muziek die je door en door kent — die filtert je brein vanzelf naar de achtergrond.")
            }
        }
    }

    // MARK: - Pagina 4: snel starten

    private var quickStartPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Zo start je")
                .font(.system(size: 26, weight: .bold))

            stepRow(1, "Speel audio af in een app (Spotify, een video, een call).")
            stepRow(2, "Klik op de geruite vlag in de menu bar — de app verschijnt in de lijst.")
            stepRow(3, "Klap de rij uit (▾) en zet de routing-schakelaar aan.")
            stepRow(4, "Sleep de L/R-slider en stel het volume per app in. Klaar. 🏁")

            Divider().padding(.vertical, 4)

            Text("Ook aan boord")
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                tipRow("**Auto-mute** — vallen je AirPods weg, gaat je Mac slapen of vergrendelt je scherm, dan pauzeert alles vanzelf.")
                tipRow("**Pomodoro** — focusblokken die meetikken in de menu bar.")
                tipRow("**To-do** — een snelle takenlijst, altijd één klik weg.")
                tipRow("**Spotify-extra's** — playlist-snelkoppelingen en ±15 sec springen voor podcasts.")
            }

            Text("macOS vraagt bij het eerste gebruik om toestemming voor systeemaudio-opname — dat is nodig om audio van andere apps te kunnen routeren.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Bouwstenen

    private func scienceCard(number: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .frame(width: 28, height: 28)
                .background(Color.accentColor.opacity(0.15))
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(.init(text)).font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func highlightCard(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .frame(width: 28)
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(.init(text)).font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func tipRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.green)
                .font(.system(size: 13))
                .padding(.top, 2)
            Text(.init(text)).font(.callout)
        }
    }

    private func stepRow(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .frame(width: 26, height: 26)
                .background(Color.accentColor.opacity(0.15))
                .clipShape(Circle())
            Text(.init(text)).font(.callout)
        }
    }

    private var footer: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0..<pageCount, id: \.self) { index in
                    Circle()
                        .fill(index == page ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: 7, height: 7)
                }
            }
            Spacer()
            if page > 0 {
                Button("Terug") {
                    withAnimation { page -= 1 }
                }
            }
            if page < pageCount - 1 {
                Button("Verder") {
                    withAnimation { page += 1 }
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button("Aan de slag 🏁") {
                    onFinish()
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }
}
