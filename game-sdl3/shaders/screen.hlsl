// The finished picture of the world: its lights, darker corners, and a red edge when this machine's player is hurt

cbuffer Numbers : register(b0, space3) {
    float3 Darkness; // How bright it is where no light is
    float Red; // From 0 to 1
    float2 Size; // Of the picture, in the screen's pixels
    float2 LightSize;
    float2 LightCorner; // Where the picture's corner is on the lights
};

[[vk::combinedImageSampler]] Texture2D World : register(t0, space2);
[[vk::combinedImageSampler]] SamplerState WorldSampler : register(s0, space2);
[[vk::combinedImageSampler]] Texture2D Light : register(t1, space2);
[[vk::combinedImageSampler]] SamplerState LightSampler : register(s1, space2);

struct Corner {
    float2 At : TEXCOORD0;
    float4 Position : SV_Position;
};

// One triangle that is larger than the screen
Corner Vertex(uint number : SV_VertexID) {
    Corner corner;
    corner.At = float2(number << 1 & 2, number & 2);
    corner.Position = float4(corner.At.x * 2 - 1, 1 - corner.At.y * 2, 0, 1);
    return corner;
}

float4 Fragment(Corner corner) : SV_Target0 {
    // Half of the light's white leaves the world as it is, and all of it makes it twice as bright
    float3 light = Light.Sample(LightSampler, (corner.At * Size + LightCorner) / LightSize).rgb + Darkness;
    float3 color = saturate(World.Sample(WorldSampler, corner.At).rgb * saturate(light) * 2);

    float2 fromMiddle = corner.At * 2 - 1;
    float edge = dot(fromMiddle, fromMiddle) * 0.5;
    edge *= edge;
    color *= 1 - 0.25 * edge;
    return float4(lerp(color, float3(0.8, 0.05, 0.1), saturate(Red * edge)), 1);
}
