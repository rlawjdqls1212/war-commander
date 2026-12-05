shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float animation_time=0.0;
uniform float gait_phase=0.0;
uniform float turn_lean=0.0;
uniform float running: hint_range(0.0,1.0)=0.0;
uniform float aiming: hint_range(0.0,1.0)=0.0;
varying vec3 fabric_position;
varying float fabric_type;

vec3 turn_x(vec3 value,float angle) {
	float s=sin(angle);
	float c=cos(angle);
	return vec3(value.x,c*value.y-s*value.z,s*value.y+c*value.z);
}

vec3 turn_y(vec3 value,float angle) {
	float s=sin(angle);
	float c=cos(angle);
	return vec3(c*value.x+s*value.z,value.y,-s*value.x+c*value.z);
}

float hash31(vec3 p) {
	p=fract(p*vec3(0.1031,0.11369,0.13787));
	p+=dot(p,p.yzx+19.19);
	return fract((p.x+p.y)*p.z);
}

float cloth_noise(vec3 p) {
	vec3 i=floor(p);
	vec3 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(mix(hash31(i),hash31(i+vec3(1,0,0)),f.x),mix(hash31(i+vec3(0,1,0)),hash31(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash31(i+vec3(0,0,1)),hash31(i+vec3(1,0,1)),f.x),mix(hash31(i+vec3(0,1,1)),hash31(i+vec3(1,1,1)),f.x),f.y),f.z);
}

void vertex() {
	fabric_position=VERTEX;
	fabric_type=UV2.y;
	float phase=gait_phase+INSTANCE_CUSTOM.r*6.283185;
	float bob=(abs(sin(phase))*0.008-0.05)*running;
	float bone=floor(UV2.x+0.5);
	// Accessory vertices for the lead gunner collapse on the other instances.
	if (bone>8.5 && INSTANCE_CUSTOM.g<0.5) {
		VERTEX=vec3(0.035,0.687,-0.174);
	}
	if (bone>=2.0 && bone<=7.0) {
		bool left=bone<5.0;
		float segment=left ? bone-2.0 : bone-5.0;
		float side=left ? -1.0 : 1.0;
		vec3 hip=vec3(side*0.069,0.510,0.004);
		vec3 knee=vec3(side*0.078,0.284,left ? -0.063 : 0.042);
		vec3 ankle=vec3(side*0.079,0.067,left ? -0.043 : 0.064);
		float cycle=fract((phase+(left ? 0.0 : 3.141593))/6.283185);
		// Stance occupies 60% of a cycle. Its linear backward sweep matches
		// body travel; only the recovery foot lifts clear of the ground.
		float swing=clamp((cycle-0.60)/0.40,0.0,1.0);
		float foot_z=cycle<0.60 ? mix(-0.21,0.21,cycle/0.60) : mix(0.21,-0.21,swing);
		float foot_lift=cycle<0.60 ? 0.0 : sin(swing*3.141593)*0.115;
		vec3 new_hip=hip+vec3(0,bob,0);
		vec3 new_ankle=mix(ankle,vec3(ankle.x,0.067+foot_lift,foot_z),running);
		float upper_length=length((knee-hip).yz);
		float lower_length=length((ankle-knee).yz);
		vec2 target=vec2(new_ankle.z-new_hip.z,new_ankle.y-new_hip.y);
		float reach=clamp(length(target),0.05,upper_length+lower_length-0.0001);
		vec2 direction=normalize(target);
		float along=(upper_length*upper_length-lower_length*lower_length+reach*reach)/(2.0*reach);
		float bend=sqrt(max(0.0,upper_length*upper_length-along*along));
		vec2 solved=direction*along+vec2(direction.y,-direction.x)*bend;
		vec3 new_knee=mix(knee,vec3(knee.x,new_hip.y+solved.y,new_hip.z+solved.x),running);
		float rest_thigh=atan(-(knee-hip).z,-(knee-hip).y);
		float rest_shin=atan(-(ankle-knee).z,-(ankle-knee).y);
		float upper_angle=atan(-(new_knee-new_hip).z,-(new_knee-new_hip).y);
		float lower_angle=atan(-(new_ankle-new_knee).z,-(new_ankle-new_knee).y);
		if (segment<0.5) {
			VERTEX=new_hip+turn_x(VERTEX-hip,upper_angle-rest_thigh);
			NORMAL=turn_x(NORMAL,upper_angle-rest_thigh);
		} else if (segment<1.5) {
			VERTEX=new_knee+turn_x(VERTEX-knee,lower_angle-rest_shin);
			NORMAL=turn_x(NORMAL,lower_angle-rest_shin);
		} else {
			float foot_angle=cycle<0.60 ? 0.0 : sin(swing*6.283185)*0.20*running;
			VERTEX=new_ankle+turn_x(VERTEX-ankle,foot_angle);
			NORMAL=turn_x(NORMAL,foot_angle);
		}
	} else {
		// A carried rifle remains in both hands; the running arms absorb each stride.
		if (bone>7.5) {
			float lift=aiming*0.16+sin(phase)*0.025*running;
			VERTEX=vec3(0,0.750,0)+turn_x(VERTEX-vec3(0,0.750,0),lift);
			NORMAL=turn_x(NORMAL,lift);
		}
		float lean=-0.075*running+sin(animation_time*1.8+INSTANCE_CUSTOM.r*6.283185)*0.003;
		float sway=sin(phase)*0.014*running+turn_lean;
		VERTEX=vec3(0,0.510,0)+turn_y(turn_x(VERTEX-vec3(0,0.510,0),lean),sway)+vec3(0,bob,0);
		NORMAL=turn_y(turn_x(NORMAL,lean),sway);
	}
}

void fragment() {
	vec3 albedo=pow(COLOR.rgb,vec3(2.2));
	float cloth=1.0-step(0.5,abs(fabric_type));
	float helmet=1.0-step(0.5,abs(fabric_type-2.0));
	float canvas=1.0-step(0.5,abs(fabric_type-3.0));
	float metal=1.0-step(0.5,abs(fabric_type-4.0));
	float grain=hash31(floor(fabric_position*245.0))-0.5;
	float mottle=cloth_noise(fabric_position*vec3(34.0,31.0,37.0));
	float camouflage=smoothstep(0.38,0.64,mottle);
	float boot_ao=mix(0.72,1.05,smoothstep(0.0,0.45,fabric_position.y));
	albedo*=1.0+(camouflage-0.5)*0.32*(cloth+helmet)+grain*0.075*(cloth+helmet+canvas);
	ALBEDO=albedo*boot_ao;
	METALLIC=metal*0.38+helmet*0.08;
	ROUGHNESS=clamp(0.84-metal*0.32-helmet*0.14+grain*0.05,0.42,0.92);
	SPECULAR=0.24+metal*0.26+helmet*0.12;
}
