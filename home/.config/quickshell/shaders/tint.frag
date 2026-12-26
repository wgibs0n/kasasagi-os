#version 440
// Paints a picture's coverage in one colour: the source's alpha times `tint` (premultiplied). CarbonIcon.qml.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 tint;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    float a = texture(source, qt_TexCoord0).a;
    fragColor = vec4(tint.rgb * tint.a, tint.a) * a * qt_Opacity;
}
