/**
 * main.c
 * Reaction Timer
 */
#include "includes.h"
#include "lcd.h"

# define LOCK_F (*((volatile unsigned long *)0x40025520))
# define CR_F (*((volatile unsigned long *)0x40025524))

volatile uint32_t counter = 0;
volatile uint32_t reaction_time = 0;
volatile bool switch_pressed = false;

void hardware_init (void) {

    SysCtlClockSet(SYSCTL_SYSDIV_5|SYSCTL_USE_PLL|SYSCTL_OSC_MAIN|SYSCTL_XTAL_16MHZ);

    SysCtlPeripheralEnable(SYSCTL_PERIPH_TIMER2);
    TimerConfigure(TIMER2_BASE, TIMER_CFG_PERIODIC);
    TimerLoadSet(TIMER2_BASE, TIMER_A,  SysCtlClockGet()/1000); // 1 ms interval
    IntEnable(INT_TIMER2A);
    TimerIntEnable(TIMER2_BASE, TIMER_TIMA_TIMEOUT);
    IntMasterEnable();
    TimerEnable(TIMER2_BASE, TIMER_A);

    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOF);
    GPIOPinTypeGPIOOutput(GPIO_PORTF_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3);
    LOCK_F = 0x4C4F434B;
    CR_F = GPIO_PIN_0 | GPIO_PIN_4;
    GPIOPinTypeGPIOInput(GPIO_PORTF_BASE, GPIO_PIN_0|GPIO_PIN_4);
    GPIOPadConfigSet(GPIO_PORTF_BASE, GPIO_PIN_0 | GPIO_PIN_4, GPIO_STRENGTH_2MA, GPIO_PIN_TYPE_STD_WPU);
}

void ledToggle(int counter) {
    // LED values - 2=RED, 4=BLUE, 8=GREEN
    if (counter) {
    if(GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3))
    {
        GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3, 0);
    }
    else
    {
        if (counter == 1) {
            GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_1, 2);
        } else if (counter == 2) {
            GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_2, 4);
        } else {
            GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_3, 8);
        }
    }
    } else {
        GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3, 0);
    }
}

void delay(int count) {
     SysCtlDelay(count);
}

void Timer2AIntHandler(void) {
    TimerIntClear(TIMER2_BASE, TIMER_TIMA_TIMEOUT);
    counter++;
}

int main(void) {
    hardware_init();
    lcd_init();

    uint32_t attempt;
    uint32_t total_time = 0;

    // Initial message
    lcd_string("Press Switch SW1");
    lcd_cursor(2,1);
    lcd_string("to start");
    ledToggle(3);
    // Wait for SW1 press to start
    while((GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_4) & GPIO_PIN_4) != 0);
    SysCtlDelay(SysCtlClockGet()/100); // 10ms debounce
    while((GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_4) & GPIO_PIN_4) == 0);

    // 5 attempts
    for(attempt = 1; attempt <= 5; attempt++) {
        // Turn on RED LED
        ledToggle(1);

        // Reset timer
        counter = 0;
        switch_pressed = false;

        // Wait for SW1 press
        while((GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_4) & GPIO_PIN_4) != 0);

        // Debounce delay (10ms)
        SysCtlDelay(SysCtlClockGet()/100);
        while((GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_4) & GPIO_PIN_4) == 0);
        reaction_time = counter;

        // Turn off LED
        ledToggle(0);

        // Subtract debounce delay from reaction time
        if(reaction_time >= 10) {
            reaction_time -= 10;
        }

        total_time += reaction_time;

        // Display result
        lcd_command(0x01);
        lcd_string("Attempt no ");
        lcd_print(1, 12, attempt, 1);
        lcd_cursor(2, 1);
        lcd_print(2, 1, reaction_time, 4);
        lcd_cursor(2, 6);
        lcd_string("ms");

        // Display for 30 seconds
        SysCtlDelay((SysCtlClockGet()/3) * 2);
    }

    // Calculate average
    uint32_t average_time = total_time / 5;

    // Display final message
    lcd_command(0x01);
    lcd_string("Now press SW2");
    lcd_cursor(2, 1);
    lcd_string("for average time");

    // Wait for SW2 press
    while((GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_0) & GPIO_PIN_0) != 0);
    SysCtlDelay(SysCtlClockGet()/100); // 10ms debounce
    while((GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_0) & GPIO_PIN_0) == 0);

    // Display average
    lcd_command(0x01);
    lcd_string("Average Time:");
    lcd_cursor(2, 1);
    lcd_print(2, 1, average_time, 4);
    lcd_cursor(2, 6);
    lcd_string("ms");

    while(1);
}
