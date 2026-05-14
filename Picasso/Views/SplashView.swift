import SwiftUI

struct SplashView: View {
    
    @State private var isActive = false
    @State private var opacity = 0.0
    
    var body: some View {
        ZStack {
            
            if isActive {
                HomeView()
            } else {
                VStack(spacing: 12) {
                    
                    Image("img_logo2")
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(1.5)
                        .frame(width: 300, height: 300)
                        .clipped()
                    
                 
                    Text("PoseLine")
                        .font(.custom("Bradley Hand", size: 128))
                        .foregroundColor(.primary)
                }
                .opacity(opacity)
                .onAppear {
                    
                    // fade in
                    withAnimation(.easeIn(duration: 1.0)) {
                        opacity = 1
                    }
                    
                    // 3.5 detik total
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                        
                        // fade out
                        withAnimation(.easeOut(duration: 0.5)) {
                            opacity = 0
                        }
                        
                        // pindah view
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            isActive = true
                        }
                    }
                }
            }
        }
    }
}
