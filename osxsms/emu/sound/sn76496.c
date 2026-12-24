#include "sn76496.h"
#include "shared.h"

#define MAX_OUTPUT  0x7FFF

/* The noise is a shift register of 16 bits, and the bit that leaves it is what
 * we hear. A 1 comes back at the other end: this is all the periodic noise does.
 * For the white noise, it also flips another bit. */
#define FB_WNOISE   0x12000
#define FB_PNOISE   0x10000

/* Each write to the noise register leaves a single 1 in it */
#define NG_PRESET   0x8000

t_SN76496 sn[MAX_76496];

/* Every 16 cycles, the chip compares the time since the last change of a wave with
 * its period, where 0 is the same as 1. So a new period already counts in the wave
 * that is playing. */
static void set_period(t_SN76496 *R,int c,int n)
{
	int period = R->UpdateStep * (n ? n : 1);

	R->Count[c] += period - R->Period[c];
	while (R->Count[c] <= 0) R->Count[c] += R->UpdateStep;
	R->Period[c] = period;
}

/* At rate 3, the wave of tone 2 is the clock of the noise. The chip keeps its own
 * clock running meanwhile. Here it does not, so a noise can start one step early or
 * late. */
static void follow_tone_2(t_SN76496 *R)
{
	R->Period[3] = R->Period[2];
	R->Count[3] = R->Count[2];
	R->Output[3] = R->Output[2];
}

/* The chip obeys at once: play with SN76496Update until now before writing */
void SN76496Write(int chip,int data)
{
    t_SN76496 *R = &sn[chip];

	/* A byte with bit 7 chooses a register and gives its low four bits. A byte
	 * without it goes to the same register: the high six bits of a period, or a
	 * whole volume, or the whole noise, which starts again. */
	if (!(data & 0x80) && (R->LastRegister == 6 || (R->LastRegister & 1)))
		data = 0x80 | (R->LastRegister << 4) | (data & 0x0f);

	if (data & 0x80)
	{
		int r = (data & 0x70) >> 4;
		int c = r/2;

		R->LastRegister = r;
		R->Register[r] = (R->Register[r] & 0x3f0) | (data & 0x0f);
		switch (r)
		{
			case 0:	/* tone 0 : frequency */
			case 2:	/* tone 1 : frequency */
			case 4:	/* tone 2 : frequency */
				set_period(R, c, R->Register[r]);
				if (r == 4)
				{
					/* update noise shift frequency */
					if ((R->Register[6] & 0x03) == 0x03)
						follow_tone_2(R);
				}
				break;
			case 1:	/* tone 0 : volume */
			case 3:	/* tone 1 : volume */
			case 5:	/* tone 2 : volume */
			case 7:	/* noise  : volume */
				R->Volume[c] = R->VolTable[data & 0x0f];
				break;
			case 6:	/* noise  : frequency, mode */
				{
					int n = R->Register[6];
					R->NoiseFB = (n & 4) ? FB_WNOISE : FB_PNOISE;
					n &= 3;
					/* N/512,N/1024,N/2048,Tone #3 output */
					if (n == 3) follow_tone_2(R);
					else set_period(R, 3, 0x10 << n);

					/* reset noise shifter */
					R->RNG = NG_PRESET;
				}
				break;
		}
	}
	else
	{
		int r = R->LastRegister;
		int c = r/2;

		switch (r)
		{
			case 0:	/* tone 0 : frequency */
			case 2:	/* tone 1 : frequency */
			case 4:	/* tone 2 : frequency */
				R->Register[r] = (R->Register[r] & 0x0f) | ((data & 0x3f) << 4);
				set_period(R, c, R->Register[r]);
				if (r == 4)
				{
					/* update noise shift frequency */
					if ((R->Register[6] & 0x03) == 0x03)
						follow_tone_2(R);
				}
				break;
		}
	}
}


/* Plays from a cycle to another, counted from the start of the buffer. A sample
 * takes several calls when a write comes in the middle of it. */
void SN76496Update(int chip,INT16 *buffer,int start,int end)
{
    int i, j;
    t_SN76496 *R = &sn[chip];

	/* In parts of a cycle, like all the times here */
	start *= R->SampleRate;
	end *= R->SampleRate;

	while (start < end)
	{
		int vol[4];
		int left;

		/* until the end of this sample, or less */
		int part = R->SampleStep - start % R->SampleStep;
		if (part > end - start) part = end - start;
		start += part;

		/* vol[] keeps track of how long each square wave stays */
		/* in the 1 position during this part of the sample. */
		vol[0] = vol[1] = vol[2] = vol[3] = 0;

		for (i = 0;i < 3;i++)
		{
			if (R->Output[i]) vol[i] += R->Count[i];
			R->Count[i] -= part;
			/* Period[i] is the half period of the square wave. Here, in each */
			/* loop I add Period[i] twice, so that at the end of the loop the */
			/* square wave is in the same status (0 or 1) it was at the start. */
			/* vol[i] is also incremented by Period[i], since the wave has been 1 */
			/* exactly half of the time, regardless of the initial position. */
			/* If we exit the loop in the middle, Output[i] has to be inverted */
			/* and vol[i] incremented only if the exit status of the square */
			/* wave is 1. */
			while (R->Count[i] <= 0)
			{
				R->Count[i] += R->Period[i];
				if (R->Count[i] > 0)
				{
					R->Output[i] ^= 1;
					if (R->Output[i]) vol[i] += R->Period[i];
					break;
				}
				R->Count[i] += R->Period[i];
				vol[i] += R->Period[i];
			}
			if (R->Output[i]) vol[i] -= R->Count[i];
		}

		/* The clock of the noise is a square wave too: when it goes up, the */
		/* shift register moves */
		left = part;
		do
		{
			int nextevent;


			if (R->Count[3] < left) nextevent = R->Count[3];
			else nextevent = left;

			if (R->RNG & 1) vol[3] += nextevent;
			R->Count[3] -= nextevent;
			if (R->Count[3] <= 0)
			{
				R->Count[3] += R->Period[3];
				R->Output[3] ^= 1;
				if (R->Output[3])
				{
					if (R->RNG & 1) R->RNG ^= R->NoiseFB;
					R->RNG >>= 1;
				}
			}

			left -= nextevent;
		} while (left > 0);

        for(j = 0; j < 4; j += 1)
            R->Sum += vol[j] * R->Volume[j];

        if(start % R->SampleStep == 0)
        {
            int out = R->Sum / R->SampleStep;
            buffer[start / R->SampleStep - 1] = out > MAX_OUTPUT ? MAX_OUTPUT : out;
            R->Sum = 0;
        }
	}
}



/* `clock` cycles last as long as SampleRate samples. So a cycle is cut into
 * SampleRate parts, and all the times are whole numbers. */
void SN76496_set_clock(int chip,int clock)
{
    t_SN76496 *R = &sn[chip];

	R->SampleStep = clock;
	R->UpdateStep = 16 * R->SampleRate;
}



void SN76496_set_gain(int chip,int gain)
{
    t_SN76496 *R = &sn[chip];
	int i;
	double out;

	gain &= 0xff;
	out = MAX_OUTPUT / 3;
	while (gain-- > 0)
        out *= 1.023292992;

	for (i = 0;i < 15;i++)
	{
		if (out > MAX_OUTPUT / 3) R->VolTable[i] = MAX_OUTPUT / 3;
		else R->VolTable[i] = out;
        out /= 1.258925412;
	}

	R->VolTable[15] = 0;
}



int SN76496_init(int chip,int clock,int volume,int sample_rate)
{
	int i;
    t_SN76496 *R = &sn[chip];

	R->SampleRate = sample_rate;
	SN76496_set_clock(chip,clock);

	for (i = 0;i < 4;i++) R->Volume[i] = 0;

	R->LastRegister = 0;
	for (i = 0;i < 8;i+=2)
	{
		R->Register[i] = 0;
		R->Register[i + 1] = 0x0f;	/* volume = 0 */
	}

	/* The chip looks at its four waves in turn, one every 4 cycles */
	for (i = 0;i < 4;i++)
	{
		R->Output[i] = 0;
		R->Period[i] = R->UpdateStep;
		R->Count[i] = 4 * (i + 1) * R->SampleRate;
	}
	R->Sum = 0;

	/* The noise register is at 0 too: a periodic noise */
	SN76496Write(chip, 0xE0);
	R->LastRegister = 0;

    SN76496_set_gain(0, (volume >> 8) & 0xFF);

	return 0;
}
