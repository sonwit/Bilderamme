import SwiftUI

/// Et bilde i full skjerm, med zoom, deling og en tydelig lukkeknapp.
struct Fullskjerm: View {
    @Environment(\.dismiss) private var lukk
    let fil: URL
    let tittel: String

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()
            if let bilde = UIImage(contentsOfFile: fil.path) {
                Zoombilde(bilde: bilde).ignoresSafeArea().accessibilityLabel(tittel)
            }
            HStack(spacing: 12) {
                Button { lukk() } label: {
                    Label("Lukk", systemImage: "xmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(.black)
                        .background(.white, in: .capsule)
                }
                ShareLink(item: fil) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.headline)
                        .frame(width: 52, height: 52)
                        .foregroundStyle(.white)
                        .background(.white.opacity(0.22), in: .circle)
                }
                .accessibilityLabel("Del")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
        }
    }
}

/// Knip for å zoome, dobbelttrykk for å zoome inn og ut.
private struct Zoombilde: UIViewRepresentable {
    let bilde: UIImage

    func makeUIView(context: Context) -> UIScrollView {
        let rull = UIScrollView()
        rull.delegate = context.coordinator
        rull.maximumZoomScale = 5
        rull.showsVerticalScrollIndicator = false
        rull.showsHorizontalScrollIndicator = false
        rull.contentInsetAdjustmentBehavior = .never
        let v = context.coordinator.visning
        v.image = bilde
        v.contentMode = .scaleAspectFit
        v.translatesAutoresizingMaskIntoConstraints = false
        rull.addSubview(v)
        NSLayoutConstraint.activate([
            v.leadingAnchor.constraint(equalTo: rull.contentLayoutGuide.leadingAnchor),
            v.trailingAnchor.constraint(equalTo: rull.contentLayoutGuide.trailingAnchor),
            v.topAnchor.constraint(equalTo: rull.contentLayoutGuide.topAnchor),
            v.bottomAnchor.constraint(equalTo: rull.contentLayoutGuide.bottomAnchor),
            v.widthAnchor.constraint(equalTo: rull.frameLayoutGuide.widthAnchor),
            v.heightAnchor.constraint(equalTo: rull.frameLayoutGuide.heightAnchor),
        ])
        let trykk = UITapGestureRecognizer(target: context.coordinator, action: #selector(Koordinator.dobbelttrykk))
        trykk.numberOfTapsRequired = 2
        rull.addGestureRecognizer(trykk)
        return rull
    }

    func updateUIView(_ rull: UIScrollView, context: Context) {}
    func makeCoordinator() -> Koordinator { Koordinator() }

    final class Koordinator: NSObject, UIScrollViewDelegate {
        let visning = UIImageView()
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { visning }

        @objc func dobbelttrykk(_ g: UITapGestureRecognizer) {
            guard let rull = g.view as? UIScrollView else { return }
            if rull.zoomScale > 1 { return rull.setZoomScale(1, animated: true) }
            let p = g.location(in: visning)
            let s = CGSize(width: rull.bounds.width / 2.5, height: rull.bounds.height / 2.5)
            rull.zoom(to: CGRect(x: p.x - s.width / 2, y: p.y - s.height / 2, width: s.width, height: s.height), animated: true)
        }
    }
}
