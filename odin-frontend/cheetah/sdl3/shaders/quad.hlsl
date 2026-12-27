// Parts of a texture, one instance each: ../gpu.odin has the same struct

cbuffer Sizes : register(b0, space1) {
    float2 Target;
    float2 Picture;
};

[[vk::combinedImageSampler]] Texture2D Atlas : register(t0, space2);
[[vk::combinedImageSampler]] SamplerState Sharp : register(s0, space2);

struct Quad {
    int4 Source : TEXCOORD0;
    float2 Middle : TEXCOORD1;
    float2 Scale : TEXCOORD2;
    float Turn : TEXCOORD3;
    float4 Color : TEXCOORD4;
};

struct Corner {
    float2 At : TEXCOORD0;
    float4 Color : TEXCOORD1;
    float4 Position : SV_Position;
};

Corner Vertex(Quad quad, uint number : SV_VertexID) {
    float2 side = float2(number & 1, number >> 1);
    float2 away = (side - 0.5) * quad.Source.zw * quad.Scale;
    float2 turned = away * cos(quad.Turn) + float2(-away.y, away.x) * sin(quad.Turn);
    float2 at = (quad.Middle + turned) / Target * 2 - 1;
    Corner corner;
    corner.At = (quad.Source.xy + side * quad.Source.zw) / Picture;
    corner.Color = quad.Color;
    corner.Position = float4(at.x, -at.y, 0, 1);
    return corner;
}

float4 Fragment(Corner corner) : SV_Target0 {
    return Atlas.Sample(Sharp, corner.At) * corner.Color;
}
