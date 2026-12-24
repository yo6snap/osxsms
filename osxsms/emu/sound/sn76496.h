#ifndef SN76496_H
#define SN76496_H

#define MAX_76496 4

typedef struct
{
	int Channel;
	int SampleRate;
	int SampleStep;		/* the length of a sample, */
	int UpdateStep;		/* and of 16 cycles: see SN76496_set_clock */
    int VolTable[16];
    int Register[8];
    int LastRegister;
    int Volume[4];
    unsigned int RNG;
    int NoiseFB;
	int Period[4];
	int Count[4];
	int Output[4];
	unsigned int Sum;	/* what the chip has given of an unfinished sample */
}t_SN76496;

extern t_SN76496 sn[MAX_76496];

void SN76496Write(int chip,int data);
void SN76496Update(int chip, signed short int *buffer,int start,int end);
void SN76496_set_clock(int chip,int clock);
void SN76496_set_gain(int chip,int gain);
int SN76496_init(int chip,int clock,int volume,int sample_rate);

#endif
