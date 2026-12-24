# 강물 등불 · 아이콘과 시작 화면

아이콘은 첨부 시안 A, 시작 화면은 강 풍경 2번을 바탕으로 내장 이미지 생성 도구로 다듬었다. 제목은 원래 게임에서 사용하는 Jua 글꼴로 Flutter에서 표시했다. 게임 코드와 기존 에셋 파일은 변경하지 않았다.

| 파일 | 크기 | 용도 |
|---|---:|---|
| [icon.png](icon.png) | 1254 × 1254 | 모서리를 자르기 전의 정사각형 원화 |
| [start-screen.png](start-screen.png) | 928 × 1695 | 제목을 넣은 게임 시작 화면 |
| [river-background.png](river-background.png) | 928 × 1695 | 게임에서 제목을 따로 띄울 때 쓰는 배경 |
| [preview.png](preview.png) | 1000 × 853 | 아이콘 형태와 시작 화면 함께 보기 |

제목은 가로 중앙, 세로 위에서 33.8%에 놓았다. 글자 크기는 배경 너비의 13.2%, 글자색은 `#FFEDC7`이다. 미리보기의 둥근 모서리와 원형은 아이콘 표시 예시다. 기기 화면 비율에 따라 외곽의 갈대와 연꽃이 일부 잘릴 수 있다.

## 아이콘 제작 프롬프트

두 번째 첨부 파일을 참조했다. 불투명 배경으로 생성했다.

```text
Edit the supplied game design sheet into ONE standalone finished SQUARE 1:1 app icon artwork. Focus solely on the large UPPER LEFT option A, the round golden lantern inside the origami paper boat. Preserve the recognizable design of A. Omit everything else from the board. The entire image is just the flat icon art filling the square, full bleed navy on all four edges and in all four corners. Absolutely NO comparison layout, letters, titles, labels, device, outer border, rounded rectangle or corner radius. No transparency.
Give this illustration a final art director's pass. Magical Korean watercolor and gouache on richly pigmented dark indigo paper. A SINGLE very warm, softly radiant, ribbed traditional orange-gold hanji paper lantern with a small vermilion red top cap, resting INSIDE one simple ivory folded paper boat, floating on midnight river water. Very direct front-on, centered, near symmetric view, exactly the silhouette from A. The lantern is perfectly nestled between the folds: the pointed front rim of the boat rises IN FRONT of the bottom of the lantern so the lower red cap is HIDDEN. Light glints in buttery yellow on the upper edges, saturated tangerine gold reflected on the inside, ivory on the broad outward facets and restrained blue-violet shading along the waterline. Crisp expressive origami center fold. No sail or mast. Lantern has a luminous lemon cream center, honey at the edges, restrained slender orange vertical ribs and fine tactile rice paper texture. Beautiful restrained warm amber halo melts into the navy above and behind it. The only surface details are a few fine elliptical, almost invisible blue ripples suggesting contact with the water, and a short bright broken brushstroke reflection in three or four tapering irregular golden horizontal slivers directly below the hull. Elegant, graphic simplicity. Large bold shapes with clear value separation at tiny home screen size. 
COMPOSITION: deep ink navy #091B38, a subtly lighter deep peacock-blue wash near the waterline, corners a little darker. Background entirely quiet, perfectly seamless. Fully visible upturned pointed hull tips span about 76% of canvas width. Lantern diameter 43% of width. Top of red top cap near y=15%, bottom of hull y=77%, glints finish by y=89%. Keep breathing room for launcher masks. No scenery, no horizon, no moon, no lettering, no stars, no plants, no rope or handle, no other objects. Exquisitely handcrafted, joyful, readable, calm and iconic. Do not draw a mockup of an icon. Deliver the square full-bleed illustration itself.
```

## 시작 화면 제작 프롬프트

첫 번째 첨부 파일과 새 아이콘을 참조했다. 불투명 배경으로 생성했다.

```text
Create ONE full-bleed, tall portrait illustration for the splash screen of our Korean game, 9:19.5 tall phone portrait, use 864 x 1872 or similar tall aspect. THIS IMAGE IS A TEXTLESS BACKGROUND PLATE, NO WRITING AT ALL. Input 1 is our design sheet, EDIT ONLY THE MIDDLE ARTWORK numbered 2, the moonlit river. EXPAND just that one panel edge to edge with true square corners. Remove its lettering completely: the renderer will overlay it later. Input 2 is the NEW definitive hero object. Use exactly its luminous ribbed red-capped amber lantern tucked inside the ivory origami boat, with the raised central triangular fold and soft blue-violet shading at the waterline. 
Art direct this into a polished, lyrical watercolor painting for a quiet Korean game. Respect the MIDDLE PANEL geometry from reference 1. A single luminous little paper lantern boat floating on a deep midnight river seen looking slightly down over the water. Deep Prussian blue and night indigo throughout with subtle rich teal ultramarine blooms of pigment in the paper, watercolor and gouache on velvety fine-grained hanji. The surface of the water fills THE WHOLE CANVAS, no horizon, no sky. Slight natural vignette. A magical intimate moment, not cluttered. Bold, intentional negative space.
At upper left and upper right, delicate sprays of hand-painted overhanging weeping willow in moody deep jade and muted olive with a few fine silver edges. Slightly asymmetric graceful tapered leaves, tips no lower than 23% of the canvas height, frame ONLY the corners. At top center between the willows, a restrained distant MOON REFLECTION made of a small broken column of softly rippling, thin, horizontal pale pearl-blue silver brush marks on the water. Fainter and cooler than the lantern, no actual moon. 
VERY IMPORTANT FOR ADDING THE GAME TITLE LATER: at 26% to 42% down leave a generous EMPTY DARK quiet stretch of blue water across the entire width. No bright elements, no lettering, no ornaments there, no title, no panel, just natural uninterrupted rich blue pigment with the most subtle water texture. 
Exact center horizontally at 56% of canvas height: the single beautiful, crisp paper lantern boat FROM IMAGE 2 floating, its vessel about 49% of screen WIDTH. Leave air around it. Warm luminous ochre-yellow and amber light hugs the lantern, pools on folds, and breaks into a few exquisite tapering liquid gold brush glints just underneath the hull. A few thin blue ripple ellipses. Make the lantern the brightest focal point. Only 5 or 6 tiny golden fireflies scattered asymmetrically around it with a luminous pinprick and soft dim small halo, varied brightness. At bottom left foreground a clump of delicate windblown reeds with cream seedheads. At bottom right foreground ONE soft pink watercolor lotus with a matching closed bud on a few overlapping muted jade lily pads, a hint of silver blue reflection. Keep these two small and along the outer corners so the water stays open and calm. Delicate cool rim light against the river. 
Full bleed artwork with beautiful cohesive brushwork and hand-cut folded paper textures. No phone, no mockup, no curved screen corners, no caption, absolutely NO title or words or letters or symbols anywhere, no additional boat, no mast or sail, no UI, no frame, no other scenes. ONE exquisite tall portrait illustration.
```

